#include <cstddef>
#include <optional>
#include <span>
#include <string_view>

namespace hid_metadata {
struct Model { unsigned short pid; std::wstring_view label; };

constexpr bool take(std::wstring_view& input, std::wstring_view prefix) {
    if (input.size() < prefix.size()) return false;
    for (std::size_t i = 0; i < prefix.size(); ++i) {
        auto c = input[i];
        if (c >= L'a' && c <= L'z') c -= L'a' - L'A';
        if (c != prefix[i]) return false;
    }
    input.remove_prefix(prefix.size());
    return true;
}
constexpr std::optional<unsigned short> hex(std::wstring_view& input, std::size_t width) {
    if (input.size() < width) return {};
    unsigned short n = 0;
    for (const auto c : input.substr(0, width)) {
        const int x = c >= L'0' && c <= L'9' ? c - L'0'
            : c >= L'A' && c <= L'F' ? c - L'A' + 10
            : c >= L'a' && c <= L'f' ? c - L'a' + 10 : -1;
        if (x < 0) return {};
        n = static_cast<unsigned short>(16 * n + x);
    }
    input.remove_prefix(width);
    return n;
}
struct Identity { unsigned short vid, pid; };
constexpr std::optional<Identity> parse_tlc_id(std::wstring_view id) {
    if (!take(id, L"HID\\VID_")) return {};
    const auto vid = hex(id, 4);
    if (!vid || !take(id, L"&PID_")) return {};
    const auto pid = hex(id, 4);
    if (!pid) return {};
    if (take(id, L"&REV_") && !hex(id, 4)) return {};
    if (take(id, L"&MI_") && !hex(id, 2)) return {};
    if (take(id, L"&COL") && !hex(id, 2)) return {};
    if (!id.empty()) return {};
    return Identity{*vid, *pid};
}

// Input is the whole REG_MULTI_SZ on the TLC devnode, never an interface
// path or parent property. Reject conflicting identities.
constexpr const Model* select_model(std::span<const wchar_t> ids,
                                    std::span<const Model> models) {
    const Model* result = nullptr;
    if (ids.size() < 2) return nullptr;
    while (!ids.empty() && ids.front() != L'\0') {
        std::size_t end = 0;
        while (end < ids.size() && ids[end] != L'\0') ++end;
        if (end == ids.size()) return nullptr;
        std::wstring_view entry(ids.data(), end);
        auto prefix_test = entry;
        if (take(prefix_test, L"HID\\VID_")) {
            const auto id = parse_tlc_id(entry);
            if (!id || id->vid != 0x05ac) return nullptr;
            const Model* match = nullptr;
            for (const auto& model : models) if (model.pid == id->pid) match = &model;
            if (!match || (result && result != match)) return nullptr;
            result = match;
        }
        ids = ids.subspan(end + 1);
    }
    if (ids.empty()) return nullptr;
    for (const auto c : ids) if (c != L'\0') return nullptr;
    return result;
}
struct Capability {
    unsigned short usage_page, usage, input_bytes, output_bytes, feature_bytes;
};
constexpr std::wstring_view collection_kind(Capability c) {
    if (c.usage_page == 1 && (c.usage == 1 || c.usage == 2)) return L"system-pointer";
    if (c.usage_page == 1 && (c.usage == 6 || c.usage == 7)) return L"system-keyboard";
    if (c.usage_page == 0x0c && c.usage == 1) return L"consumer-control";
    if (c.usage_page >= 0xff00) return L"vendor-defined-candidate";
    if (c.usage_page == 0x0d) return L"digitizer-candidate";
    return L"other";
}
} // namespace hid_metadata

#ifdef HID_METADATA_TESTS
using namespace hid_metadata;
constexpr Model candidates[]{{0x0269,L"mouse"},{0x0267,L"keyboard"}};
template<std::size_t N> constexpr const Model* sel(const wchar_t (&id)[N]) {
    return select_model(id, candidates);
}
static_assert(sel(L"hid\\vid_05ac&pid_0269\0") == &candidates[0]);
static_assert(sel(L"HID\\VID_05AC&PID_0269&REV_0001&MI_02&COL01\0HID\\VID_05AC&PID_0269&MI_02&COL01\0HID_DEVICE\0") == &candidates[0]);
static_assert(sel(L"HID\\VID_05AC&PID_0267&COLff\0") == &candidates[1]);
static_assert(!sel(L"HID\\VID_05AC&PID_FFFF\0"));
static_assert(!sel(L"HID\\VID_045E&PID_0267\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267F\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267&MI_01&REV_0001\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267&COLG0\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267\0HID\\VID_05AC&PID_0269\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267\0\0HID_DEVICE\0"));
static_assert(!sel(L"HID\\VID_05AC&PID_0267"));
static_assert(!sel(L"HID_DEVICE_SYSTEM_KEYBOARD\0"));
static_assert(!sel(L"BTHENUM\\{00001124-0000-1000-8000-00805F9B34FB}_VID&000205AC_PID&0267\0"));
static_assert(!sel(L"\\\\?\\hid#vid_05ac&pid_0267\0"));
static_assert(collection_kind({1,1,1,2,3}) == L"system-pointer");
static_assert(collection_kind({1,6,1,2,3}) == L"system-keyboard");
static_assert(collection_kind({0x0c,1,1,2,3}) == L"consumer-control");
static_assert(collection_kind({0xff00,1,1,2,3}) == L"vendor-defined-candidate");
static_assert(collection_kind({0x0d,1,1,2,3}) == L"digitizer-candidate");
static_assert(collection_kind({0,0,1,2,3}) == L"other");
#endif

#if defined(_WIN32) && defined(HID_METADATA_WINDOWS_PROBE) && !defined(HID_METADATA_TESTS)
#include <windows.h>
#include <setupapi.h>
#include <hidsdi.h>
#include <hidpi.h>
#include <iostream>
#include <memory>
#include <new>
#include <vector>

using namespace hid_metadata;
namespace {
constexpr Model models[]{
    {0x030d,L"mouse"}, {0x0269,L"mouse"}, {0x0323,L"mouse"},
    {0x0267,L"keyboard"}, {0x026c,L"keyboard"}, {0x029c,L"keyboard"},
    {0x029a,L"keyboard"}, {0x029f,L"keyboard"}, {0x0320,L"keyboard"},
    {0x0321,L"keyboard"}, {0x0322,L"keyboard"}
};
constexpr DWORD max_property_bytes = 65536;
constexpr DWORD max_interfaces = 4096;
struct Set { HDEVINFO h; ~Set(){ SetupDiDestroyDeviceInfoList(h); } };
struct File { HANDLE h; ~File(){ CloseHandle(h); } };
struct Preparsed { PHIDP_PREPARSED_DATA p; ~Preparsed(){ HidD_FreePreparsedData(p); } };

const Model* select_devnode(HDEVINFO set, SP_DEVINFO_DATA& dev) {
    DWORD type = 0, bytes = 0;
    if (SetupDiGetDeviceRegistryPropertyW(set, &dev, SPDRP_HARDWAREID, &type,
                                        nullptr, 0, &bytes) ||
        GetLastError() != ERROR_INSUFFICIENT_BUFFER ||
        bytes < sizeof(wchar_t)*2 || bytes > max_property_bytes ||
        bytes % sizeof(wchar_t)) return nullptr;
    std::vector<wchar_t> ids(bytes/sizeof(wchar_t));
    DWORD actual = 0;
    if (!SetupDiGetDeviceRegistryPropertyW(set, &dev, SPDRP_HARDWAREID, &type,
                                          reinterpret_cast<PBYTE>(ids.data()), bytes, &actual) ||
        type != REG_MULTI_SZ || actual != bytes) return nullptr;
    return select_model(ids, models);
}

std::optional<Capability> read_caps(const wchar_t* path, const Model& model) {
    HANDLE handle = CreateFileW(path, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                               OPEN_EXISTING, 0, nullptr);
    if (handle == INVALID_HANDLE_VALUE) return {};
    File file{handle};
    HIDD_ATTRIBUTES attr{};
    attr.Size = sizeof(attr);
    if (!HidD_GetAttributes(file.h, &attr) || attr.VendorID != 0x05ac ||
        attr.ProductID != model.pid) return {};
    PHIDP_PREPARSED_DATA raw = nullptr;
    if (!HidD_GetPreparsedData(file.h, &raw) || !raw) return {};
    Preparsed data{raw};
    HIDP_CAPS caps{};
    if (HidP_GetCaps(data.p, &caps) != HIDP_STATUS_SUCCESS) return {};
    return Capability{caps.UsagePage,caps.Usage,caps.InputReportByteLength,
                      caps.OutputReportByteLength,caps.FeatureReportByteLength};
}
} // namespace

int main(int argc, char** argv) {
    const std::string_view arg = argc == 2 ? std::string_view(argv[1]) : std::string_view{};
    if (arg != "--mouse" && arg != "--keyboard") {
        std::wcerr << L"Choose one family: --mouse or --keyboard. Metadata only.\n";
        return 2;
    }
    const std::wstring_view family = arg == "--mouse" ? L"mouse" : L"keyboard";
    GUID hid{};
    HidD_GetHidGuid(&hid);
    HDEVINFO device_set = SetupDiGetClassDevsW(&hid, nullptr, nullptr,
                                              DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
    if (device_set == INVALID_HANDLE_VALUE) return 2;
    Set set{device_set};
    unsigned candidates = 0, capabilities = 0, unresolved = 0;
    bool complete = false;
    std::wcout << L"family\tpid\tusage_page\tusage\tinput_bytes\toutput_bytes\tfeature_bytes\tkind\n";
    for (DWORD i = 0; i < max_interfaces; ++i) {
        SP_DEVICE_INTERFACE_DATA iface{};
        iface.cbSize = sizeof(iface);
        if (!SetupDiEnumDeviceInterfaces(set.h, nullptr, &hid, i, &iface)) {
            complete = GetLastError() == ERROR_NO_MORE_ITEMS;
            break;
        }
        SP_DEVINFO_DATA dev{};
        dev.cbSize = sizeof(dev);
        DWORD bytes = 0;
        if (SetupDiGetDeviceInterfaceDetailW(set.h, &iface, nullptr, 0, &bytes, &dev) ||
            GetLastError() != ERROR_INSUFFICIENT_BUFFER ||
            bytes < sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W) || bytes > max_property_bytes) {
            ++unresolved;
            continue;
        }
        const auto* model = select_devnode(set.h, dev);
        if (!model || model->label != family) continue;
        ++candidates;
        auto storage = std::make_unique<std::byte[]>(bytes);
        auto* detail = new (storage.get()) SP_DEVICE_INTERFACE_DETAIL_DATA_W{};
        detail->cbSize = sizeof(*detail);
        SP_DEVINFO_DATA confirmed{};
        confirmed.cbSize = sizeof(confirmed);
        if (!SetupDiGetDeviceInterfaceDetailW(set.h, &iface, detail, bytes, nullptr, &confirmed) ||
            dev.DevInst != confirmed.DevInst || select_devnode(set.h, confirmed) != model) continue;
        const auto cap = read_caps(detail->DevicePath, *model);
        if (!cap) continue;
        ++capabilities;
        std::wcout << model->label << L'\t' << std::hex << model->pid << L'\t' << cap->usage_page
                   << L'\t' << cap->usage << L'\t' << std::dec << cap->input_bytes << L'\t'
                   << cap->output_bytes << L'\t' << cap->feature_bytes << L'\t'
                   << collection_kind(*cap) << L'\n';
    }
    std::wcerr << L"TLC scan: candidates=" << candidates << L" caps=" << capabilities
               << L" unresolved_interfaces=" << unresolved << L" complete=" << complete << L'\n';
    // Zero matches never means the hardware lacks an accessory collection.
    return !complete || unresolved || candidates != capabilities ? 2 : candidates ? 0 : 1;
}
#endif
