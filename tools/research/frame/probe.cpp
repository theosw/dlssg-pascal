// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#define NOMINMAX
#include <windows.h>
#include <d3d11.h>
#include <d3d12.h>
#include <dxgi1_6.h>
#include <d3dkmthk.h>
#include <wrl/client.h>
#include <cstdio>
#include <filesystem>
#include <unordered_map>
#include <variant>
#include <string>
#include <type_traits>
#include <fstream>
#include <vector>
#include <map>
#include <bcrypt.h>
#include "originals.h"
#include <nvsdk_ngx.h>
using Microsoft::WRL::ComPtr;
		class ResearchParameters final : public NVSDK_NGX_Parameter
		{
		public:
			void Set(const char* a_name, unsigned long long a_value) override { Put(a_name, a_value); }
			void Set(const char* a_name, float a_value) override { Put(a_name, a_value); }
			void Set(const char* a_name, double a_value) override { Put(a_name, a_value); }
			void Set(const char* a_name, unsigned int a_value) override { Put(a_name, a_value); }
			void Set(const char* a_name, int a_value) override { Put(a_name, a_value); }
			void Set(const char* a_name, ID3D11Resource* a_value) override { Put(a_name, static_cast<void*>(a_value)); }
			void Set(const char* a_name, ID3D12Resource* a_value) override { Put(a_name, static_cast<void*>(a_value)); }
			void Set(const char* a_name, void* a_value) override { Put(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, unsigned long long* a_value) const override { return Number(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, float* a_value) const override { return Number(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, double* a_value) const override { return Number(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, unsigned int* a_value) const override { return Number(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, int* a_value) const override { return Number(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, ID3D11Resource** a_value) const override { return Pointer(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, ID3D12Resource** a_value) const override { return Pointer(a_name, a_value); }
			NVSDK_NGX_Result Get(const char* a_name, void** a_value) const override { return Pointer(a_name, a_value); }
			void Reset() override { values_.clear(); }
			std::size_t Count() const { return values_.size(); }

		private:
			using Value = std::variant<unsigned long long, float, double, unsigned int, int, void*>;

			template <class T>
			void Put(const char* a_name, T a_value)
			{
				if (a_name) { values_[a_name] = a_value; }
			}

			template <class T>
			NVSDK_NGX_Result Number(const char* a_name, T* a_value) const
			{
				const auto it = a_name ? values_.find(a_name) : values_.end();
				if (it == values_.end() || !a_value || std::holds_alternative<void*>(it->second)) { return NVSDK_NGX_Result_Fail; }
				std::visit([&](auto stored) {
					if constexpr (!std::is_pointer_v<decltype(stored)>) { *a_value = static_cast<T>(stored); }
				}, it->second);
				return NVSDK_NGX_Result_Success;
			}

			template <class T>
			NVSDK_NGX_Result Pointer(const char* a_name, T** a_value) const
			{
				const auto it = a_name ? values_.find(a_name) : values_.end();
				if (it == values_.end() || !a_value || !std::holds_alternative<void*>(it->second)) { return NVSDK_NGX_Result_Fail; }
				*a_value = static_cast<T*>(std::get<void*>(it->second));
				return NVSDK_NGX_Result_Success;
			}

			std::unordered_map<std::string, Value> values_;
		};
static HMODULE provider,core;static std::wstring corePath;
using Query=void*(__cdecl*)(unsigned); static Query query;
using CuModule=int(__cdecl*)(ID3D12Device*,const void*,unsigned,void**);static CuModule realCu;

static std::vector<unsigned char> pack;
static std::map<void*,unsigned> modules;
static unsigned long long Hash(const void* p,size_t n){auto h=14695981039346656037ull;for(size_t i=0;i<n;++i){h^=((const unsigned char*)p)[i];h*=1099511628211ull;}return h;}
static std::vector<unsigned char> Read(const std::filesystem::path& path){std::ifstream f(path,std::ios::binary);return {std::istreambuf_iterator<char>(f),{}};}
static std::string Sha(const std::vector<unsigned char>& b){unsigned char digest[32]{};BCRYPT_ALG_HANDLE a{};if(BCryptOpenAlgorithmProvider(&a,BCRYPT_SHA256_ALGORITHM,nullptr,0))ExitProcess(94);if(BCryptHash(a,nullptr,0,(PUCHAR)b.data(),(ULONG)b.size(),digest,32))ExitProcess(94);BCryptCloseAlgorithmProvider(a,0);char out[65]{};for(int i=0;i<32;++i)sprintf_s(out+2*i,3,"%02x",digest[i]);return out;}
#include "pack_loader.h"
#include "png.h"
#include "telemetry.h"
static std::vector<std::pair<unsigned,std::vector<unsigned char>>> captures;
static int __cdecl StopModule(ID3D12Device* d,const void* b,unsigned n,void** h){
 if(!d||!b||!n||!h)return realCu(d,b,n,h);
 for(unsigned i=0;i<70;++i){const auto& o=originals[i];if((const BYTE*)b!=(BYTE*)provider+o.rva||n!=o.bytes)continue;
 Require(Hash(b,n)==o.hash,"original program identity");auto& blob=replacements.at(i);auto r=realCu(d,blob.data(),(unsigned)blob.size(),h);Require(r==0,"CreateCuModule failed");modules[*h]=i;return r;}
 throw std::runtime_error("unknown original CUDA module");
}
struct Dim {unsigned x,y,z;};struct Launch {void* function;Dim grid,block;unsigned shared;const void* params;unsigned bytes;};struct LaunchEx:Launch{void** kernelParams;};
static_assert(sizeof(Launch)==56&&sizeof(LaunchEx)==64);
struct Func{unsigned program;std::string name;};static std::map<void*,Func> functions;
using Function=int(*)(ID3D12Device*,void*,const char*,void**);static Function realFunction;
static int FunctionHook(ID3D12Device*d,void*m,const char*n,void**f){auto r=realFunction(d,m,n,f);printf("FUNCTION program=%u entry=%s status=%d\n",modules.at(m),n,r);if(!r)functions[*f]={modules.at(m),n};return r;}
using Chain=int(*)(ID3D12GraphicsCommandList*,const Launch*,unsigned);using ChainEx=int(*)(ID3D12GraphicsCommandList*,const LaunchEx*,unsigned);static Chain realChain;static ChainEx realChainEx;
static unsigned frame=0;
static Json Dims(Dim d){return {d.x,d.y,d.z};}
static Dim From(const Json& j){return {j.at(0),j.at(1),j.at(2)};}
template<class T>static std::vector<T> Transform(const T*k,unsigned n){
 Require(k&&n,"empty launch chain");std::vector<T> changed(k,k+n);
 for(auto& v:changed){auto& f=functions.at(v.function);auto network=f.program<14?"DL2":f.program<39?"DL1":"utility";unsigned matches=0;auto originalGrid=Dims(v.grid),originalBlock=Dims(v.block);
  for(auto& rule:manifest.at("launch_rules"))if(rule.at("program")==std::to_string(f.program)&&rule.at("network")==network&&rule.at("output")==Json({outputWidth,outputHeight})&&rule.at("original_grid")==originalGrid&&rule.at("original_block")==originalBlock){Require(++matches==1,"ambiguous launch rules");v.grid=From(rule.at("grid"));v.block=From(rule.at("block"));v.shared=rule.value("shared",v.shared);}
  auto& e=compiled.at(f.program).at(f.name);auto b=std::array<unsigned,3>{v.block.x,v.block.y,v.block.z};auto threads=(unsigned long long)b[0]*b[1]*b[2];
  Require(threads&&threads<=1024&&b[0]<=1024&&b[1]<=1024&&b[2]<=64&&v.grid.x&&v.grid.x<=2147483647&&v.grid.y&&v.grid.y<=65535&&v.grid.z&&v.grid.z<=65535,"illegal launch dimensions");
  if(e.required[0])Require(b==e.required,"compiled reqntid mismatch program "+std::to_string(f.program));
  if(e.maximum[0])Require(threads<=(unsigned long long)e.maximum[0]*e.maximum[1]*e.maximum[2],"compiled maxntid mismatch program "+std::to_string(f.program));
  Require(e.shared+v.shared<=49152,"compiled shared memory bound");Require(v.bytes==e.parameterBytes&&v.params,"compiled parameter block mismatch");
  frameLaunches.push_back({{"program",f.program},{"entry",f.name},{"grid",Dims(v.grid)},{"block",Dims(v.block)},{"original_grid",originalGrid},{"original_block",originalBlock},{"shared",v.shared},{"argument_bytes",v.bytes},{"rule_matches",matches},{"chain_count",n}});
 }
 return changed;
}

static ComPtr<ID3D12QueryHeap> timerHeap;static bool perKernelTiming=true;static unsigned timerIndex=2;struct Timed {unsigned first,count;};static std::vector<Timed> intervals;
static int ChainHook(ID3D12GraphicsCommandList*l,const Launch*k,unsigned n){if(!l||!k||!n)return realChain(l,k,n);auto changed=Transform(k,n);k=changed.data();unsigned at=timerIndex; if(timerHeap&&perKernelTiming){if(at+2>4096)ExitProcess(27);l->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,timerIndex++);}auto r=realChain(l,k,n);if(timerHeap&&perKernelTiming){l->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,timerIndex++);intervals.push_back({at,n});}return r;}
static int ChainExHook(ID3D12GraphicsCommandList*l,const LaunchEx*k,unsigned n){if(!l||!k||!n)return realChainEx(l,k,n);auto changed=Transform(k,n);k=changed.data();unsigned at=timerIndex;if(timerHeap&&perKernelTiming){if(at+2>4096)ExitProcess(27);l->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,timerIndex++);}auto r=realChainEx(l,k,n);if(timerHeap&&perKernelTiming){l->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,timerIndex++);intervals.push_back({at,n});}return r;}
static void StopLegacyReal(){printf("STOP_BEFORE_LEGACY_CUBIN; no legacy program loaded\n");fflush(stdout);ExitProcess(78);}
struct LegacyV2 {size_t inSize,outSize;ID3D12Device* device;const void* blob;unsigned bytes;};
using L2=int(*)(LegacyV2*);static L2 l2;
static int LV2(LegacyV2* p){if(p&&p->device&&p->blob&&p->bytes)StopLegacyReal();auto r=l2(p);printf("LegacyV2 null presence probe=%d\n",r);return r;}
using L0=int(*)(ID3D12Device*,const void*,unsigned,unsigned,unsigned,unsigned,void**);static L0 l0;
static int LBase(ID3D12Device*d,const void*b,unsigned n,unsigned x,unsigned y,unsigned z,void**h){if(d&&b&&n)StopLegacyReal();auto r=l0(d,b,n,x,y,z,h);printf("LegacyBase null presence probe=%d\n",r);return r;}
using LE=int(*)(ID3D12Device*,const void*,unsigned,unsigned,unsigned,unsigned,unsigned,const char*,void**);static LE le;
static int LEx(ID3D12Device*d,const void*b,unsigned n,unsigned x,unsigned y,unsigned z,unsigned sh,const char*name,void**h){if(d&&b&&n)StopLegacyReal();auto r=le(d,b,n,x,y,z,sh,name,h);printf("LegacyEx null presence probe=%d\n",r);return r;}
using LN=int(*)(ID3D12Device*,const void*,unsigned,unsigned,unsigned,unsigned,const char*,void**);static LN ln;
static int LName(ID3D12Device*d,const void*b,unsigned n,unsigned x,unsigned y,unsigned z,const char*name,void**h){if(d&&b&&n)StopLegacyReal();auto r=ln(d,b,n,x,y,z,name,h);printf("LegacyName null presence probe=%d\n",r);return r;}
static void* __cdecl Q(unsigned id){auto p=query(id);if(!p)return p;printf("NVAPI_QUERY id=%08x ptr=%p\n",id,p);switch(id){case 0xe2436e22:realFunction=(Function)p;return (void*)FunctionHook;case 0x24973538:realChain=(Chain)p;return (void*)ChainHook;case 0x846a9bf0:realChainEx=(ChainEx)p;return (void*)ChainExHook;case 0x299f5fdc:l2=(L2)p;return (void*)LV2;case 0x2a2c79e8:l0=(L0)p;return (void*)LBase;case 0x3151211b:le=(LE)p;return (void*)LEx;case 0x1dc7261f:ln=(LN)p;return (void*)LName;case 0xad1a677d:realCu=(CuModule)p;return (void*)StopModule;}return p;}
static FARPROC WINAPI GPA(HMODULE m,LPCSTR n){auto p=GetProcAddress(m,n);if((uintptr_t)n>65535 && !strcmp(n,"nvapi_QueryInterface")){query=(Query)p;return (FARPROC)Q;}return p;}
static DWORD WINAPI ModulePath(HMODULE m,LPWSTR b,DWORD n){if(m&&m!=provider&&!corePath.empty()){wcsncpy_s(b,n,corePath.c_str(),_TRUNCATE);return (DWORD)wcslen(b);}return GetModuleFileNameW(m,b,n);}
static void Patch(void* p,const void* b,size_t n){DWORD old; if(!VirtualProtect(p,n,PAGE_EXECUTE_READWRITE,&old))ExitProcess(91);memcpy(p,b,n);FlushInstructionCache(GetCurrentProcess(),p,n);DWORD x;VirtualProtect(p,n,old,&x);}
static void Hook(const char* name,void* target){auto b=(BYTE*)provider;auto nt=(IMAGE_NT_HEADERS64*)(b+((IMAGE_DOS_HEADER*)b)->e_lfanew);auto d=(IMAGE_IMPORT_DESCRIPTOR*)(b+nt->OptionalHeader.DataDirectory[1].VirtualAddress);int count=0;
 for(;d->Name;++d){if(!d->OriginalFirstThunk)continue;auto orig=(IMAGE_THUNK_DATA64*)(b+d->OriginalFirstThunk);auto slot=(IMAGE_THUNK_DATA64*)(b+d->FirstThunk);for(;orig->u1.AddressOfData;++orig,++slot){if(IMAGE_SNAP_BY_ORDINAL64(orig->u1.Ordinal))continue;auto s=(IMAGE_IMPORT_BY_NAME*)(b+orig->u1.AddressOfData);if(!strcmp((char*)s->Name,name)){Patch(&slot->u1.Function,&target,sizeof(target));++count;}}}printf("hook %s slots=%d\n",name,count);if(!count)ExitProcess(92);
}
static void Gate(unsigned rva,const char* before,const char* after,size_t n){auto p=(BYTE*)provider+rva;if(memcmp(p,before,n)){printf("gate mismatch %x\n",rva);ExitProcess(93);}Patch(p,after,n);printf("in-memory gate %x\n",rva);}

static unsigned GetSm(void* obj){auto p=(BYTE*)obj; if(p[0x370])return *(unsigned*)(p+0x36c);switch(*(unsigned*)(p+0x368)){case 0x130:return 61;case 0x160:return 75;case 0x170:return 86;case 0x180:return 90;case 0x190:return 89;case 0x1b0:return 120;default:return 10000;}}
static void Prepare(){
 // Single-threaded pre-init transaction: qualify all bodies/sites/pack before any write.
 if(Hash((BYTE*)provider+0x1b6c0,0x76)!=0x9ff9056703bfdf13ull)ExitProcess(93);
 if(memcmp((BYTE*)provider+0x4da50,"\x7e\x23",2)||memcmp((BYTE*)provider+0x4db91,"\x7e\x20",2))ExitProcess(93);
 BYTE jump[12]={0x48,0xb8};auto target=(void*)GetSm;memcpy(jump+2,&target,8);jump[10]=0xff;jump[11]=0xe0;
 Patch((BYTE*)provider+0x1b6c0,jump,12);Patch((BYTE*)provider+0x4da50,"\x90\x90",2);Patch((BYTE*)provider+0x4db91,"\x90\x90",2);
 printf("PREPARED physical-SM61 mapping and PTX network selection together\n");
}
int wmain(int argc,wchar_t**argv) try {
 CoInitializeEx(nullptr,COINIT_MULTITHREADED);setvbuf(stdout,nullptr,_IONBF,0);Require(argc==2,"usage: frame-probe.exe run.json");auto cfg=Json::parse(Read(argv[1]));
 nativeReference=cfg.value("native",false);outputWidth=cfg.at("width");outputHeight=cfg.at("height");repeatCount=cfg.value("repeat",8u);outputDir=cfg.at("out").get<std::string>();std::filesystem::create_directories(outputDir);
 Require((outputWidth==1920&&outputHeight==1080)||(outputWidth==2560&&outputHeight==1440),"unsupported resolution");Require(repeatCount>=1&&repeatCount<=100,"repeat range");
 auto providerPath=std::filesystem::absolute(cfg.at("provider").get<std::string>());auto providerBytes=Read(providerPath);Require(Sha(providerBytes)=="ff6e90eb78b827927dff5b4ecc6b1c870c2e9bca29ed9f48c7d348cc9e170b82","provider hash");
 if(!nativeReference)LoadPack(cfg.at("pack").get<std::string>(),cfg.at("baseline").get<std::string>());
 if(cfg.value("validate_only",false)){printf("VALIDATION_OK\n");return 0;}
 results={{"schema",1},{"fixture","integration-sdr-pan-v1"},{"native",nativeReference},{"provider_sha256",Sha(providerBytes)},{"pack_sha256",packFingerprint},{"output",{outputWidth,outputHeight}},{"render",{1280,720}},{"warmup_frames",4},{"repeat",repeatCount},{"frames",Json::array()}};
 ComPtr<IDXGIFactory6> f;CreateDXGIFactory1(IID_PPV_ARGS(&f));ComPtr<IDXGIAdapter1> a;
 for(unsigned i=0;f->EnumAdapters1(i,&a)==S_OK;++i){DXGI_ADAPTER_DESC1 d{};a->GetDesc1(&d);if(d.VendorId==0x10de)break;a.Reset();}if(!a)return 2;DXGI_ADAPTER_DESC1 desc{};a->GetDesc1(&desc);Require(nativeReference?wcsstr(desc.Description,L"RTX 4080 SUPER")!=nullptr:desc.DeviceId==0x1b82,"wrong GPU");wprintf(L"adapter=%s device=%04x VRAM=%llu LUID=%x:%x\n",desc.Description,desc.DeviceId,desc.DedicatedVideoMemory,desc.AdapterLuid.HighPart,desc.AdapterLuid.LowPart);
 D3DKMT_OPENADAPTERFROMLUID open{};open.AdapterLuid=desc.AdapterLuid;auto st=D3DKMTOpenAdapterFromLuid(&open);printf("OpenAdapter status=%08x\n",st);if(st==0){D3DKMT_WDDM_2_7_CAPS caps{};D3DKMT_QUERYADAPTERINFO qi{};qi.hAdapter=open.hAdapter;qi.Type=KMTQAITYPE_WDDM_2_7_CAPS;qi.pPrivateDriverData=&caps;qi.PrivateDriverDataSize=sizeof(caps);st=D3DKMTQueryAdapterInfo(&qi);printf("WDDM27 status=%08x HwSchSupported=%u HwSchEnabled=%u HwSchEnabledByDefault=%u raw=%08x\n",st,caps.HwSchSupported,caps.HwSchEnabled,caps.HwSchEnabledByDefault,caps.Value);D3DKMT_CLOSEADAPTER close{open.hAdapter};D3DKMTCloseAdapter(&close);}
 ComPtr<ID3D12Device> dev;auto hr=D3D12CreateDevice(a.Get(),D3D_FEATURE_LEVEL_12_0,IID_PPV_ARGS(&dev));printf("D3D12 FL12_0=%08x\n",hr);if(FAILED(hr))return 3;
 ComPtr<IDXGIAdapter3> a3;a.As(&a3);DXGI_QUERY_VIDEO_MEMORY_INFO vi{};hr=a3->QueryVideoMemoryInfo(0,DXGI_MEMORY_SEGMENT_GROUP_LOCAL,&vi);printf("budget hr=%08x budget=%llu usage=%llu\n",hr,vi.Budget,vi.CurrentUsage);
 D3D12_FEATURE_DATA_D3D12_OPTIONS3 o3{};hr=dev->CheckFeatureSupport(D3D12_FEATURE_D3D12_OPTIONS3,&o3,sizeof(o3));printf("options3 hr=%08x CastingFullyTypedFormatSupported=%d\n",hr,o3.CastingFullyTypedFormatSupported);
 for(auto type:{D3D12_COMMAND_LIST_TYPE_DIRECT,D3D12_COMMAND_LIST_TYPE_COMPUTE,D3D12_COMMAND_LIST_TYPE_COPY}){D3D12_COMMAND_QUEUE_DESC q{};q.Type=type;ComPtr<ID3D12CommandQueue> qq;hr=dev->CreateCommandQueue(&q,IID_PPV_ARGS(&qq));printf("queue type=%u hr=%08x\n",type,hr);}
 for(auto fmt:{DXGI_FORMAT_R8G8B8A8_UNORM,DXGI_FORMAT_R16G16_FLOAT,DXGI_FORMAT_R32_FLOAT,DXGI_FORMAT_R16G16B16A16_FLOAT,DXGI_FORMAT_R10G10B10A2_UNORM}){D3D12_FEATURE_DATA_FORMAT_SUPPORT fs{fmt};hr=dev->CheckFeatureSupport(D3D12_FEATURE_FORMAT_SUPPORT,&fs,sizeof(fs));printf("format=%u hr=%08x support1=%08x support2=%08x\n",fmt,hr,fs.Support1,fs.Support2);}
 provider=LoadLibraryExW(providerPath.c_str(),nullptr,LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR|LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);printf("provider=%p err=%u\n",provider,GetLastError());if(!provider)return 4;
 if(!nativeReference)Prepare();else printf("NATIVE_REFERENCE original provider SM89 path; no code patches or CUDA hooks\n");auto arch=(unsigned(*)())GetProcAddress(provider,"NVSDK_NGX_GetGPUArchitecture");printf("provider minArch=%x\n",arch());
 wchar_t folder[32768]{};DWORD bytes=sizeof(folder);auto rr=RegGetValueW(HKEY_LOCAL_MACHINE,L"SOFTWARE\\NVIDIA Corporation\\Global\\NGXCore",L"FullPath",RRF_RT_REG_SZ,nullptr,folder,&bytes);printf("NGX registry=%u\n",rr);corePath=(std::filesystem::path(folder)/L"_nvngx.dll").wstring();core=LoadLibraryExW(corePath.c_str(),nullptr,LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR|LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);wprintf(L"core=%p path=%s\n",core,corePath.c_str());
 if(!nativeReference)Hook("GetProcAddress",(void*)GPA);Hook("GetModuleFileNameW",(void*)ModulePath);
 NVSDK_NGX_FeatureDiscoveryInfo di{};di.SDKVersion=(NVSDK_NGX_Version)0x13;di.FeatureID=NVSDK_NGX_Feature_FrameGeneration;di.ApplicationDataPath=outputDir.c_str();NVSDK_NGX_FeatureRequirement req{};auto reqfn=(decltype(&NVSDK_NGX_D3D12_GetFeatureRequirements))GetProcAddress(provider,"NVSDK_NGX_D3D12_GetFeatureRequirements");auto rq=reqfn(a.Get(),&di,&req);printf("Provider requirements=%08x flags=%x minHW=%x minOS=%s\n",rq,(unsigned)req.FeatureSupported,req.MinHWArchitecture,req.MinOSVersion);
 using Init=NVSDK_NGX_Result(*)(unsigned long long,const wchar_t*,ID3D12Device*,NVSDK_NGX_Version,const NVSDK_NGX_Parameter*);auto init=(Init)GetProcAddress(provider,"NVSDK_NGX_D3D12_Init_Ext");auto r=init(0x0876232c,outputDir.c_str(),dev.Get(),(NVSDK_NGX_Version)0x13,nullptr);printf("Init_Ext=%08x\n",r);if(NVSDK_NGX_FAILED(r))return 5;
 ResearchParameters params;using Populate=NVSDK_NGX_Result(*)(NVSDK_NGX_Parameter*);auto populate=(Populate)GetProcAddress(provider,"NVSDK_NGX_D3D12_PopulateParameters_Impl");r=populate(&params);printf("Populate=%08x count=%zu\n",r,params.Count());using PopDev=NVSDK_NGX_Result(*)(ID3D12Device*,NVSDK_NGX_Parameter*);auto pd=(PopDev)GetProcAddress(provider,"NVSDK_NGX_D3D12_PopulateDeviceParameters_Impl");r=pd(dev.Get(),&params);printf("PopulateDevice=%08x count=%zu\n",r,params.Count());
 for(auto s:{"FrameGeneration.Available","FrameGeneration.NeedsUpdatedDriver","FrameGeneration.FeatureInitResult","DLSSG.MultiFrameCountMax"}){unsigned v=0;auto x=params.Get(s,&v);printf("param %s result=%08x value=%08x\n",s,x,v);}
 {perKernelTiming=cfg.value("instrumented",false);results["instrumented"]=perKernelTiming;unsigned outW=outputWidth,outH=outputHeight;ComPtr<ID3D12CommandAllocator> al;dev->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT,IID_PPV_ARGS(&al));ComPtr<ID3D12GraphicsCommandList> cl;dev->CreateCommandList(0,D3D12_COMMAND_LIST_TYPE_DIRECT,al.Get(),nullptr,IID_PPV_ARGS(&cl));params.Set("DLSSG.Width",outW);params.Set("DLSSG.Height",outH);params.Set("DLSSG.InternalWidth",1280u);params.Set("DLSSG.InternalHeight",720u);params.Set("DLSSG.BackbufferFormat",(unsigned)DXGI_FORMAT_R8G8B8A8_UNORM);params.Set("Width",1280u);params.Set("Height",720u);params.Set("OutWidth",1280u);params.Set("OutHeight",720u);params.Set("DLSSG.MultiFrameCount",1u);NVSDK_NGX_Handle* h{};auto create=(decltype(&NVSDK_NGX_D3D12_CreateFeature))GetProcAddress(provider,"NVSDK_NGX_D3D12_CreateFeature");r=create(cl.Get(),NVSDK_NGX_Feature_FrameGeneration,&params,&h);printf("CreateFeature=%08x handle=%p\n",r,h);if(NVSDK_NGX_FAILED(r))return 10;
 D3D12_COMMAND_QUEUE_DESC qd{};ComPtr<ID3D12CommandQueue> queue;dev->CreateCommandQueue(&qd,IID_PPV_ARGS(&queue));ComPtr<ID3D12Fence> fence;dev->CreateFence(0,D3D12_FENCE_FLAG_NONE,IID_PPV_ARGS(&fence));auto event=CreateEventW(nullptr,FALSE,FALSE,nullptr);unsigned long long seq=0;
 auto submit=[&](){if(FAILED(cl->Close()))ExitProcess(20);ID3D12CommandList* lists[]={cl.Get()};queue->ExecuteCommandLists(1,lists);if(FAILED(queue->Signal(fence.Get(),++seq)))ExitProcess(21);fence->SetEventOnCompletion(seq,event);if(WaitForSingleObject(event,30000)!=WAIT_OBJECT_0){printf("RETIRE_TIMEOUT device=%08x\n",dev->GetDeviceRemovedReason());ExitProcess(22);}if(FAILED(dev->GetDeviceRemovedReason()))ExitProcess(23);al->Reset();cl->Reset(al.Get(),nullptr);};submit();

 float identity[16]={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1};
 params.Set("DLSSG.Reset",1u);params.Set("DLSSG.ClipToPrevClip",(void*)identity);params.Set("DLSSG.PrevClipToClip",(void*)identity);params.Set("DLSSG.CameraViewToClip",(void*)identity);params.Set("DLSSG.ClipToCameraView",(void*)identity);
 params.Set("DLSSG.MvecScaleX",1.f/1280);params.Set("DLSSG.MvecScaleY",1.f/720);params.Set("DLSSG.CameraNear",0.1f);params.Set("DLSSG.CameraFar",1000.f);params.Set("DLSSG.CameraFOV",1.04719755f);params.Set("DLSSG.CameraAspectRatio",float(outW)/outH);params.Set("DLSSG.CameraUpY",1.f);params.Set("DLSSG.CameraRightX",1.f);params.Set("DLSSG.CameraFwdZ",1.f);params.Set("DLSSG.DepthInverted",0u);params.Set("DLSSG.CameraMotionIncluded",1u);params.Set("DLSSG.MultiFrameIndex",1u);
 std::vector<ComPtr<ID3D12Resource>> uploads;
 auto texture=[&](unsigned w,unsigned ht,DXGI_FORMAT fmt,unsigned bpp,int kind){
 D3D12_HEAP_PROPERTIES hp{};hp.Type=D3D12_HEAP_TYPE_DEFAULT;D3D12_RESOURCE_DESC td{};td.Dimension=D3D12_RESOURCE_DIMENSION_TEXTURE2D;td.Width=w;td.Height=ht;td.DepthOrArraySize=1;td.MipLevels=1;td.Format=fmt;td.SampleDesc.Count=1;td.Flags=D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;ComPtr<ID3D12Resource> tex;
 if(FAILED(dev->CreateCommittedResource(&hp,D3D12_HEAP_FLAG_NONE,&td,D3D12_RESOURCE_STATE_COPY_DEST,nullptr,IID_PPV_ARGS(&tex))))ExitProcess(24);
 D3D12_PLACED_SUBRESOURCE_FOOTPRINT fp{};UINT rows{};UINT64 rowBytes{},total{};dev->GetCopyableFootprints(&td,0,1,0,&fp,&rows,&rowBytes,&total);hp.Type=D3D12_HEAP_TYPE_UPLOAD;D3D12_RESOURCE_DESC bd{};bd.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;bd.Width=total;bd.Height=1;bd.DepthOrArraySize=1;bd.MipLevels=1;bd.SampleDesc.Count=1;bd.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;ComPtr<ID3D12Resource> up;if(FAILED(dev->CreateCommittedResource(&hp,D3D12_HEAP_FLAG_NONE,&bd,D3D12_RESOURCE_STATE_GENERIC_READ,nullptr,IID_PPV_ARGS(&up))))ExitProcess(25);BYTE* data{};up->Map(0,nullptr,(void**)&data);memset(data,0,total);
 for(unsigned y=0;y<ht;++y)for(unsigned x=0;x<w;++x){auto px=data+fp.Offset+y*fp.Footprint.RowPitch+x*bpp;if(kind==0){px[0]=BYTE(32+180*x/w);px[1]=BYTE(32+180*y/ht);px[2]=BYTE(((x/48+y/48)%2)*96+32);px[3]=255;}else if(kind==1){float d=0.2f+0.6f*float(y)/ht;memcpy(px,&d,4);}else if(kind==2){unsigned short mv[2]={0x3c00,0};memcpy(px,mv,4);}}up->Unmap(0,nullptr);
 D3D12_TEXTURE_COPY_LOCATION dst{};dst.pResource=tex.Get();dst.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;D3D12_TEXTURE_COPY_LOCATION src{};src.pResource=up.Get();src.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;src.PlacedFootprint=fp;cl->CopyTextureRegion(&dst,0,0,0,&src,nullptr);D3D12_RESOURCE_BARRIER barrier{};barrier.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;barrier.Transition.pResource=tex.Get();barrier.Transition.StateBefore=D3D12_RESOURCE_STATE_COPY_DEST;barrier.Transition.StateAfter=D3D12_RESOURCE_STATE_COMMON;barrier.Transition.Subresource=D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;cl->ResourceBarrier(1,&barrier);uploads.push_back(up);return tex;};
 auto color=texture(outW,outH,DXGI_FORMAT_R8G8B8A8_UNORM,4,0),depth=texture(1280,720,DXGI_FORMAT_R32_FLOAT,4,1),motion=texture(1280,720,DXGI_FORMAT_R16G16_FLOAT,4,2),interpolated=texture(outW,outH,DXGI_FORMAT_R8G8B8A8_UNORM,4,3),real=texture(outW,outH,DXGI_FORMAT_R8G8B8A8_UNORM,4,3);
 params.Set("DLSSG.Backbuffer",color.Get());params.Set("DLSSG.HUDLess",color.Get());params.Set("DLSSG.Depth",depth.Get());params.Set("DLSSG.MVecs",motion.Get());params.Set("DLSSG.OutputInterpolated",interpolated.Get());params.Set("DLSSG.OutputReal",real.Get());submit();

 D3D12_QUERY_HEAP_DESC qh{};qh.Type=D3D12_QUERY_HEAP_TYPE_TIMESTAMP;qh.Count=4096;if(FAILED(dev->CreateQueryHeap(&qh,IID_PPV_ARGS(&timerHeap))))return 28;
 D3D12_HEAP_PROPERTIES rh{};rh.Type=D3D12_HEAP_TYPE_READBACK;D3D12_RESOURCE_DESC rb{};rb.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;rb.Width=4096*8;rb.Height=1;rb.DepthOrArraySize=1;rb.MipLevels=1;rb.SampleDesc.Count=1;rb.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;ComPtr<ID3D12Resource> times;if(FAILED(dev->CreateCommittedResource(&rh,D3D12_HEAP_FLAG_NONE,&rb,D3D12_RESOURCE_STATE_COPY_DEST,nullptr,IID_PPV_ARGS(&times))))return 29;UINT64 frequency{};queue->GetTimestampFrequency(&frequency);
 auto evaluate=(decltype(&NVSDK_NGX_D3D12_EvaluateFeature))GetProcAddress(provider,"NVSDK_NGX_D3D12_EvaluateFeature");
 auto td=interpolated->GetDesc();D3D12_PLACED_SUBRESOURCE_FOOTPRINT outputFp{};UINT64 outputBytes{};dev->GetCopyableFootprints(&td,0,1,0,&outputFp,nullptr,nullptr,&outputBytes);rb.Width=outputBytes;ComPtr<ID3D12Resource> pixels;if(FAILED(dev->CreateCommittedResource(&rh,D3D12_HEAP_FLAG_NONE,&rb,D3D12_RESOURCE_STATE_COPY_DEST,nullptr,IID_PPV_ARGS(&pixels))))return 30;
 auto transition=[&](ID3D12Resource* res,D3D12_RESOURCE_STATES before,D3D12_RESOURCE_STATES after){D3D12_RESOURCE_BARRIER b{};b.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;b.Transition.pResource=res;b.Transition.Subresource=D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;b.Transition.StateBefore=before;b.Transition.StateAfter=after;cl->ResourceBarrier(1,&b);};
 for(frame=0;frame<4+repeatCount;++frame){
 BYTE* data{};uploads[0]->Map(0,nullptr,(void**)&data);for(unsigned y=0;y<outH;++y)for(unsigned x=0;x<outW;++x){auto px=data+outputFp.Offset+y*outputFp.Footprint.RowPitch+x*4;float fx=std::max(0.f,float(x)-1.5f*frame);px[0]=BYTE(32+180*fx/outW);px[1]=BYTE(32+180*y/outH);px[2]=BYTE(((unsigned(fx)/48+y/48)%2)*96+32);px[3]=255;}uploads[0]->Unmap(0,nullptr);transition(color.Get(),D3D12_RESOURCE_STATE_COMMON,D3D12_RESOURCE_STATE_COPY_DEST);D3D12_TEXTURE_COPY_LOCATION inputDst{};inputDst.pResource=color.Get();inputDst.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;D3D12_TEXTURE_COPY_LOCATION inputSrc{};inputSrc.pResource=uploads[0].Get();inputSrc.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;inputSrc.PlacedFootprint=outputFp;cl->CopyTextureRegion(&inputDst,0,0,0,&inputSrc,nullptr);transition(color.Get(),D3D12_RESOURCE_STATE_COPY_DEST,D3D12_RESOURCE_STATE_COMMON);submit();
 timerIndex=2;intervals.clear();frameLaunches=Json::array();params.Set("DLSSG.Reset",frame==0?1u:0u);params.Set("DLSSG.BackbufferFrameID",(unsigned long long)frame);cl->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,0);r=evaluate(cl.Get(),h,&params,nullptr);printf("Evaluate frame=%u result=%08x\n",frame,r);if(NVSDK_NGX_FAILED(r))return 11;cl->EndQuery(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,1);cl->ResolveQueryData(timerHeap.Get(),D3D12_QUERY_TYPE_TIMESTAMP,0,timerIndex,times.Get(),0);
 transition(interpolated.Get(),D3D12_RESOURCE_STATE_COMMON,D3D12_RESOURCE_STATE_COPY_SOURCE);D3D12_TEXTURE_COPY_LOCATION pd{};pd.pResource=pixels.Get();pd.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;pd.PlacedFootprint=outputFp;D3D12_TEXTURE_COPY_LOCATION ps{};ps.pResource=interpolated.Get();ps.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;cl->CopyTextureRegion(&pd,0,0,0,&ps,nullptr);transition(interpolated.Get(),D3D12_RESOURCE_STATE_COPY_SOURCE,D3D12_RESOURCE_STATE_COMMON);submit();BYTE* image{};D3D12_RANGE imageRange{0,size_t(outputBytes)};pixels->Map(0,&imageRange,(void**)&image);auto fingerprint=Hash(image,size_t(outputBytes));unsigned mn=255,mx=0;unsigned long long sum=0;std::vector<unsigned char> tight;for(unsigned y=0;y<outH;++y){auto row=image+outputFp.Offset+y*outputFp.Footprint.RowPitch;tight.insert(tight.end(),row,row+outW*4);for(unsigned x=0;x<outW;++x)for(unsigned c=0;c<3;++c){auto v=row[x*4+c];mn=std::min(mn,unsigned(v));mx=std::max(mx,unsigned(v));sum+=v;}}printf("PIXELS frame=%u fingerprint=%016llx min=%u max=%u mean=%.6f\n",frame,fingerprint,mn,mx,double(sum)/(outW*outH*3));if(frame>=4)captures.emplace_back(frame,tight);D3D12_RANGE noWrite{0,0};pixels->Unmap(0,&noWrite);UINT64* ticks{};D3D12_RANGE range{0,size_t(timerIndex)*8};times->Map(0,&range,(void**)&ticks);printf("FRAME_GPU frame=%u ms=%.6f chains=%zu frequency=%llu\n",frame,1000.*double(ticks[1]-ticks[0])/frequency,intervals.size(),frequency);for(auto t:intervals)printf("CHAIN_GPU frame=%u index=%u count=%u ms=%.6f\n",frame,(t.first-2)/2,t.count,1000.*double(ticks[t.first+1]-ticks[t.first])/frequency);Json record={{"frame",frame},{"gpu_ms",1000.*double(ticks[1]-ticks[0])/frequency},{"sha256",Sha(tight)},{"launches",frameLaunches}};record["telemetry"]=Telemetry();record["chains"]=Json::array();for(auto t:intervals)record["chains"].push_back({{"index",(t.first-2)/2},{"count",t.count},{"gpu_ms",1000.*double(ticks[t.first+1]-ticks[t.first])/frequency}});results["frames"].push_back(record);D3D12_RANGE none{0,0};times->Unmap(0,&none);}

 }
 for(auto& capture:captures)SavePng(outputDir/("frame-"+std::to_string(capture.first)+".png"),capture.second,outputWidth,outputHeight);
 std::ofstream resultFile(outputDir/"result.json");resultFile<<results.dump(2);Require(resultFile.good(),"result write failed");printf("COMPLETE frames=%u\n",4+repeatCount);
 // No queue submission, feature destruction or shutdown on partial state. Process exit owns cleanup.
 return 0;
} catch(const std::exception& e){fprintf(stderr,"REFUSED: %s\n",e.what());return 100;}
