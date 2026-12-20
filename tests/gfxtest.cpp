// gfxtest: verifies the Wine + D3DMetal graphics path used by the Queens Domain wrapper.
// Usage: gfxtest.exe [dx11|dx12] [seconds]
// dx11: draws a spinning, colour-cycling triangle (runtime-compiled HLSL).
// dx12: clears the swap chain with cycling colours (device + queue + swap chain + present).
// Writes results to gfxtest.log next to the exe and exits after N seconds (default 15).
#include <windows.h>
#include <d3d11.h>
#include <d3d12.h>
#include <dxgi1_4.h>
#include <d3dcompiler.h>
#include <cmath>
#include <cstdio>
#include <cstring>

static FILE* g_log;
static void logf(const char* fmt, ...) {
    va_list a; va_start(a, fmt); vfprintf(g_log, fmt, a); va_end(a);
    fputc('\n', g_log); fflush(g_log);
}
#define CHECK(hr, what) do { HRESULT _h = (hr); if (FAILED(_h)) { logf("FAIL %s hr=0x%08lx", what, (unsigned long)_h); return 1; } } while (0)

static LRESULT CALLBACK WndProc(HWND h, UINT m, WPARAM w, LPARAM l) {
    if (m == WM_DESTROY) { PostQuitMessage(0); return 0; }
    if (m == WM_LBUTTONDOWN) logf("INPUT mouse click at %d,%d", (int)(short)LOWORD(l), (int)(short)HIWORD(l));
    if (m == WM_KEYDOWN) logf("INPUT key 0x%02x", (unsigned)w);
    return DefWindowProcW(h, m, w, l);
}

static const char* kShader = R"(
struct V { float4 p : SV_Position; float4 c : COLOR; };
V vs(float4 p : POSITION, float4 c : COLOR) {
    V o; o.p = p; o.c = c;
    return o;
}
float4 ps(V i) : SV_Target { return i.c; }
)";

static void logAdapter(IDXGIAdapter* ad) {
    DXGI_ADAPTER_DESC d{}; ad->GetDesc(&d);
    char name[256]; WideCharToMultiByte(CP_UTF8, 0, d.Description, -1, name, sizeof name, 0, 0);
    logf("ADAPTER %s vram=%lluMB", name, (unsigned long long)(d.DedicatedVideoMemory >> 20));
}

static bool pump() {
    MSG m; while (PeekMessageW(&m, 0, 0, 0, PM_REMOVE)) { if (m.message == WM_QUIT) return false; TranslateMessage(&m); DispatchMessageW(&m); }
    return true;
}

static int runDx11(HWND hwnd, int W, int H, double secs) {
    DXGI_SWAP_CHAIN_DESC sd{}; sd.BufferCount = 2; sd.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    sd.BufferDesc.Width = W; sd.BufferDesc.Height = H; sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    sd.OutputWindow = hwnd; sd.SampleDesc.Count = 1; sd.Windowed = TRUE; sd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    ID3D11Device* dev; ID3D11DeviceContext* ctx; IDXGISwapChain* sc; D3D_FEATURE_LEVEL fl;
    CHECK(D3D11CreateDeviceAndSwapChain(0, D3D_DRIVER_TYPE_HARDWARE, 0, 0, 0, 0, D3D11_SDK_VERSION, &sd, &sc, &dev, &fl, &ctx), "D3D11CreateDeviceAndSwapChain");
    logf("DX11 device ok, feature level 0x%x", (unsigned)fl);
    { IDXGIDevice* dd; dev->QueryInterface(__uuidof(IDXGIDevice), (void**)&dd); IDXGIAdapter* ad; dd->GetAdapter(&ad); logAdapter(ad); }
    ID3D11Texture2D* bb; sc->GetBuffer(0, __uuidof(ID3D11Texture2D), (void**)&bb);
    ID3D11RenderTargetView* rtv; CHECK(dev->CreateRenderTargetView(bb, 0, &rtv), "CreateRenderTargetView");
    ID3DBlob *vsb, *psb, *err;
    if (FAILED(D3DCompile(kShader, strlen(kShader), 0, 0, 0, "vs", "vs_5_0", 0, 0, &vsb, &err)) ||
        FAILED(D3DCompile(kShader, strlen(kShader), 0, 0, 0, "ps", "ps_5_0", 0, 0, &psb, &err))) {
        logf("FAIL D3DCompile: %s", err ? (const char*)err->GetBufferPointer() : "?"); return 1;
    }
    logf("DX11 shaders compiled");
    ID3D11VertexShader* vs; ID3D11PixelShader* ps;
    CHECK(dev->CreateVertexShader(vsb->GetBufferPointer(), vsb->GetBufferSize(), 0, &vs), "CreateVertexShader");
    CHECK(dev->CreatePixelShader(psb->GetBufferPointer(), psb->GetBufferSize(), 0, &ps), "CreatePixelShader");
    D3D11_BUFFER_DESC bd{}; bd.ByteWidth = 96; bd.Usage = D3D11_USAGE_DYNAMIC; bd.BindFlags = D3D11_BIND_VERTEX_BUFFER; bd.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;
    ID3D11Buffer* cb; CHECK(dev->CreateBuffer(&bd, 0, &cb), "CreateBuffer");
    D3D11_INPUT_ELEMENT_DESC ie[2] = {
        {"POSITION", 0, DXGI_FORMAT_R32G32B32A32_FLOAT, 0, 0, D3D11_INPUT_PER_VERTEX_DATA, 0},
        {"COLOR", 0, DXGI_FORMAT_R32G32B32A32_FLOAT, 0, 16, D3D11_INPUT_PER_VERTEX_DATA, 0}};
    ID3D11InputLayout* il; CHECK(dev->CreateInputLayout(ie, 2, vsb->GetBufferPointer(), vsb->GetBufferSize(), &il), "CreateInputLayout");
    D3D11_RASTERIZER_DESC rd{}; rd.FillMode = D3D11_FILL_SOLID; rd.CullMode = D3D11_CULL_NONE; rd.DepthClipEnable = TRUE;
    ID3D11RasterizerState* rs; CHECK(dev->CreateRasterizerState(&rd, &rs), "CreateRasterizerState");
    D3D11_VIEWPORT vp{0, 0, (float)W, (float)H, 0, 1};
    LARGE_INTEGER f, t0, t; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&t0);
    long frames = 0; double el = 0;
    while (pump() && el < secs) {
        QueryPerformanceCounter(&t); el = double(t.QuadPart - t0.QuadPart) / f.QuadPart;
        D3D11_MAPPED_SUBRESOURCE ms; ctx->Map(cb, 0, D3D11_MAP_WRITE_DISCARD, 0, &ms); { float* d = (float*)ms.pData;
          for (int i = 0; i < 3; ++i) { float a = (float)el + i * 2.0943951f;
            float* v = d + i * 8;
            v[0] = 0.6f * std::cos(a); v[1] = 0.6f * std::sin(a) * 1.6f; v[2] = 0; v[3] = 1;
            v[4] = 0.5f + 0.5f * std::cos((float)el + i); v[5] = 0.5f + 0.5f * std::sin((float)el * 1.3f + i);
            v[6] = 0.5f + 0.5f * std::sin((float)el * 0.7f); v[7] = 1; } }
        ctx->Unmap(cb, 0);
        float clear[4] = {0.05f, 0.05f, 0.1f, 1}; ctx->ClearRenderTargetView(rtv, clear);
        ctx->OMSetRenderTargets(1, &rtv, 0); ctx->RSSetViewports(1, &vp); ctx->RSSetState(rs);
        ctx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        { UINT st = 32, off = 0; ctx->IASetVertexBuffers(0, 1, &cb, &st, &off); } ctx->IASetInputLayout(il);
        ctx->VSSetShader(vs, 0, 0); ctx->PSSetShader(ps, 0, 0);
        ctx->Draw(3, 0);
        CHECK(sc->Present(1, 0), "Present");
        ++frames;
    }
    logf("DX11 OK frames=%ld seconds=%.1f fps=%.1f", frames, el, frames / el);
    return 0;
}

static int runDx12(HWND hwnd, int W, int H, double secs) {
    IDXGIFactory4* fac; CHECK(CreateDXGIFactory1(__uuidof(IDXGIFactory4), (void**)&fac), "CreateDXGIFactory1");
    IDXGIAdapter1* ad; CHECK(fac->EnumAdapters1(0, &ad), "EnumAdapters1"); logAdapter(ad);
    ID3D12Device* dev; CHECK(D3D12CreateDevice(ad, D3D_FEATURE_LEVEL_11_0, __uuidof(ID3D12Device), (void**)&dev), "D3D12CreateDevice");
    logf("DX12 device ok");
    D3D12_COMMAND_QUEUE_DESC qd{}; ID3D12CommandQueue* q; CHECK(dev->CreateCommandQueue(&qd, __uuidof(ID3D12CommandQueue), (void**)&q), "CreateCommandQueue");
    DXGI_SWAP_CHAIN_DESC1 sd{}; sd.Width = W; sd.Height = H; sd.Format = DXGI_FORMAT_R8G8B8A8_UNORM; sd.SampleDesc.Count = 1;
    sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT; sd.BufferCount = 2; sd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    IDXGISwapChain1* sc1; CHECK(fac->CreateSwapChainForHwnd(q, hwnd, &sd, 0, 0, &sc1), "CreateSwapChainForHwnd");
    IDXGISwapChain3* sc; sc1->QueryInterface(__uuidof(IDXGISwapChain3), (void**)&sc);
    D3D12_DESCRIPTOR_HEAP_DESC hd{}; hd.NumDescriptors = 2; hd.Type = D3D12_DESCRIPTOR_HEAP_TYPE_RTV;
    ID3D12DescriptorHeap* heap; CHECK(dev->CreateDescriptorHeap(&hd, __uuidof(ID3D12DescriptorHeap), (void**)&heap), "CreateDescriptorHeap");
    UINT inc = dev->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_RTV);
    ID3D12Resource* bufs[2];
    for (UINT i = 0; i < 2; ++i) {
        CHECK(sc->GetBuffer(i, __uuidof(ID3D12Resource), (void**)&bufs[i]), "GetBuffer");
        D3D12_CPU_DESCRIPTOR_HANDLE hnd = heap->GetCPUDescriptorHandleForHeapStart(); hnd.ptr += i * inc;
        dev->CreateRenderTargetView(bufs[i], 0, hnd);
    }
    ID3D12CommandAllocator* alloc; CHECK(dev->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT, __uuidof(ID3D12CommandAllocator), (void**)&alloc), "CreateCommandAllocator");
    ID3D12GraphicsCommandList* cl; CHECK(dev->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, alloc, 0, __uuidof(ID3D12GraphicsCommandList), (void**)&cl), "CreateCommandList");
    cl->Close();
    ID3D12Fence* fence; UINT64 fv = 0; CHECK(dev->CreateFence(0, D3D12_FENCE_FLAG_NONE, __uuidof(ID3D12Fence), (void**)&fence), "CreateFence");
    HANDLE ev = CreateEventW(0, FALSE, FALSE, 0);
    LARGE_INTEGER f, t0, t; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&t0);
    long frames = 0; double el = 0;
    while (pump() && el < secs) {
        QueryPerformanceCounter(&t); el = double(t.QuadPart - t0.QuadPart) / f.QuadPart;
        UINT bi = sc->GetCurrentBackBufferIndex();
        alloc->Reset(); cl->Reset(alloc, 0);
        D3D12_RESOURCE_BARRIER b{}; b.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION; b.Transition.pResource = bufs[bi];
        b.Transition.Subresource = D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;
        b.Transition.StateBefore = D3D12_RESOURCE_STATE_PRESENT; b.Transition.StateAfter = D3D12_RESOURCE_STATE_RENDER_TARGET;
        cl->ResourceBarrier(1, &b);
        D3D12_CPU_DESCRIPTOR_HANDLE hnd = heap->GetCPUDescriptorHandleForHeapStart(); hnd.ptr += bi * inc;
        float c[4] = {0.5f + 0.5f * (float)std::cos(el), 0.5f + 0.5f * (float)std::sin(el * 1.3), 0.6f, 1};
        cl->ClearRenderTargetView(hnd, c, 0, 0);
        b.Transition.StateBefore = D3D12_RESOURCE_STATE_RENDER_TARGET; b.Transition.StateAfter = D3D12_RESOURCE_STATE_PRESENT;
        cl->ResourceBarrier(1, &b); cl->Close();
        ID3D12CommandList* lists[] = {cl}; q->ExecuteCommandLists(1, lists);
        CHECK(sc->Present(1, 0), "Present");
        q->Signal(fence, ++fv);
        if (fence->GetCompletedValue() < fv) { fence->SetEventOnCompletion(fv, ev); WaitForSingleObject(ev, INFINITE); }
        ++frames;
    }
    logf("DX12 OK frames=%ld seconds=%.1f fps=%.1f", frames, el, frames / el);
    return 0;
}

int WINAPI wWinMain(HINSTANCE inst, HINSTANCE, PWSTR, int) {
    int argc; LPWSTR* argv = CommandLineToArgvW(GetCommandLineW(), &argc);
    // Accepts "dx11|dx12 [seconds]" or Unreal-style flags ("-dx12 -windowed ..."): any arg containing
    // "dx12" selects DX12, the first plain number is the duration (default 15s, or 1h when launched with flags).
    bool dx12 = false, flags = false; double secs = 0;
    for (int i = 1; i < argc; ++i) {
        if (wcsstr(argv[i], L"dx12")) dx12 = true;
        if (argv[i][0] == L'-') flags = true;
        else if (!secs && _wtof(argv[i]) > 0) secs = _wtof(argv[i]);
    }
    if (!secs) secs = flags ? 3600.0 : 15.0;
    wchar_t path[MAX_PATH]; GetModuleFileNameW(0, path, MAX_PATH); wcscpy(wcsrchr(path, L'\\') + 1, L"gfxtest.log");
    g_log = _wfopen(path, L"a");
    logf("--- gfxtest %s", dx12 ? "dx12" : "dx11");
    SetProcessDPIAware();
    logf("SCREEN %dx%d", GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    WNDCLASSW wc{}; wc.lpfnWndProc = WndProc; wc.hInstance = inst; wc.lpszClassName = L"gfxtest"; wc.hCursor = LoadCursor(0, IDC_ARROW);
    RegisterClassW(&wc);
    int W = 1280, H = 720; RECT r{0, 0, W, H}; AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, FALSE);
    HWND hwnd = CreateWindowW(L"gfxtest", dx12 ? L"gfxtest - DirectX 12" : L"gfxtest - DirectX 11", WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                              CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left, r.bottom - r.top, 0, 0, inst, 0);
    int rc = dx12 ? runDx12(hwnd, W, H, secs) : runDx11(hwnd, W, H, secs);
    logf("EXIT %d", rc); fclose(g_log);
    return rc;
}
