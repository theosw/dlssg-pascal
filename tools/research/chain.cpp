// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <bcrypt.h>
#include <cuda.h>
#include "json.hpp"
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <set>
#include <algorithm>
#include <cstring>
#include <iomanip>
#include <sstream>
using J=nlohmann::json;namespace fs=std::filesystem;
using Bytes=std::vector<unsigned char>;
Bytes read(fs::path p){std::ifstream f(p,std::ios::binary);if(!f)throw std::runtime_error("read "+p.string());return Bytes(std::istreambuf_iterator<char>(f),{});}
void write(fs::path p,const Bytes&b){std::ofstream f(p,std::ios::binary);f.write((const char*)b.data(),b.size());if(!f)throw std::runtime_error("write "+p.string());}
J json(fs::path p){auto b=read(p);return J::parse(b);}
void save(fs::path p,J j){std::ofstream f(p);f<<j.dump(2);if(!f)throw std::runtime_error("write json");}
std::string sha(const Bytes& b){BCRYPT_ALG_HANDLE a;BCRYPT_HASH_HANDLE h;unsigned char out[32];if(BCryptOpenAlgorithmProvider(&a,BCRYPT_SHA256_ALGORITHM,0,0)||BCryptCreateHash(a,&h,0,0,0,0,0)||BCryptHashData(h,(PUCHAR)b.data(),(ULONG)b.size(),0)||BCryptFinishHash(h,out,32,0))throw std::runtime_error("SHA256");BCryptDestroyHash(h);BCryptCloseAlgorithmProvider(a,0);std::ostringstream s;for(auto c:out)s<<std::hex<<std::setw(2)<<std::setfill('0')<<int(c);return s.str();}
void verify(fs::path p,std::string s){if(sha(read(p))!=s)throw std::runtime_error("hash mismatch "+p.string());}
HMODULE driver;
template<class T>T get(const char*n){auto p=GetProcAddress(driver,n);if(!p)throw std::runtime_error(n);return reinterpret_cast<T>(p);}
#define API(fn) auto fn=get<decltype(&::fn)>(#fn)
void check(CUresult r,int line){if(r){auto err=get<decltype(&::cuGetErrorName)>("cuGetErrorName");const char*n="unknown";err(r,&n);throw std::runtime_error("line "+std::to_string(line)+" "+std::string(n)+" ("+std::to_string(r)+")");}}
#define ck(r) check((r),__LINE__)
double median(std::vector<float> v){std::sort(v.begin(),v.end());return v.size()%2?v[v.size()/2]:(v[v.size()/2]+v[v.size()/2-1])/2;}
Bytes unhex(std::string s){Bytes b;for(size_t i=0;i<s.size();i+=2)b.push_back((unsigned char)std::stoul(s.substr(i,2),0,16));return b;}
struct Buffer{J meta;CUdeviceptr base=0,p=0;Bytes initial;};
struct Launch{J meta;CUfunction f;std::vector<Bytes> args;std::vector<void*> argv;};
int main(int argc,char**argv){try{
 std::map<std::string,std::string> opt;for(int i=1;i<argc;i+=2){if(i+1==argc)throw std::runtime_error("options need values");opt[argv[i]]=argv[i+1];}
 fs::path pack=opt.at("--pack"),fixture=opt.at("--fixture"),out=opt.at("--out");if(fs::is_directory(pack))pack/="pack.json";
 int repeats=opt.count("--repeat")?std::stoi(opt["--repeat"]):9; if(repeats<1||repeats>1000)throw std::runtime_error("repeat 1..1000");
 fs::create_directories(out);J manifest=json(pack),data=json(fixture);if(manifest.at("format")!="TRPDLSSG-HC1"||manifest.at("provider_sha256")!=data.at("provider_sha256"))throw std::runtime_error("identity");
 for(auto& it:manifest["programs"].items())verify(pack.parent_path()/it.value()["file"].get<std::string>(),it.value()["sha256"]);
 driver=LoadLibraryW(L"nvcuda.dll");if(!driver)throw std::runtime_error("no driver");
 API(cuInit);API(cuDeviceGetCount);API(cuDeviceGet);API(cuDeviceComputeCapability);API(cuDeviceGetName);API(cuDriverGetVersion);API(cuCtxCreate_v2);API(cuMemAlloc_v2);API(cuMemFree_v2);API(cuMemcpyHtoD_v2);API(cuMemcpyDtoH_v2);API(cuMemsetD8_v2);API(cuModuleLoad);API(cuModuleGetFunction);API(cuLaunchKernel);API(cuCtxSynchronize);API(cuEventCreate);API(cuEventRecord);API(cuEventRecordWithFlags);API(cuEventSynchronize);API(cuEventElapsedTime);API(cuEventDestroy);API(cuStreamCreate);API(cuStreamBeginCapture);API(cuStreamEndCapture);API(cuGraphInstantiateWithFlags);API(cuGraphLaunch);API(cuGraphExecDestroy);API(cuGraphDestroy);
 ck(cuInit(0));int count;ck(cuDeviceGetCount(&count));CUdevice dev=-1;int arch=manifest["arch"];
 for(int i=0;i<count;i++){CUdevice d;int a,b;ck(cuDeviceGet(&d,i));ck(cuDeviceComputeCapability(&a,&b,d));if(a*10+b==arch){dev=d;break;}}if(dev==-1)throw std::runtime_error("required GPU architecture absent");
 char name[256];int ver;ck(cuDeviceGetName(name,256,dev));ck(cuDriverGetVersion(&ver));CUcontext ctx;ck(cuCtxCreate_v2(&ctx,0,dev));CUstream stream;ck(cuStreamCreate(&stream,CU_STREAM_NON_BLOCKING));
 J result={{"gpu",name},{"driver",ver},{"pack_sha256",sha(read(pack))},{"fixture_sha256",sha(read(fixture))},{"repeat",repeats},{"warmup","at least 200 GPU ms per network"},{"timing","CUDA graph whole chain; direct stream event edges for attribution; resets excluded"},{"networks",J::array()}};
 std::map<std::string,CUmodule> modules;
 for(auto net:data["networks"]){std::string nn=net["network"];if(opt.count("--network")&&opt["--network"]!=nn)continue;
  std::map<uint64_t,Buffer> buffers;uint32_t seed=0x315926u;
  for(auto b:net["buffers"]){Buffer v;v.meta=b;size_t n=b["bytes"];v.initial.resize(n);std::string kind=b["kind"];
   if(kind=="weights"){fs::path p=fixture.parent_path()/b["file"].get<std::string>();verify(p,b["sha256"]);v.initial=read(p);if(v.initial.size()!=n)throw std::runtime_error("weight size");}
   else if(b.value("role","")=="input")for(size_t k=0;k<n;k+=2){seed^=seed<<13;seed^=seed>>17;seed^=seed<<5;uint16_t h=uint16_t(0x2400+(seed&0x17ff));if(seed&0x80000000)h|=0x8000;memcpy(v.initial.data()+k,&h,2);}
   ck(cuMemAlloc_v2(&v.base,n+512));v.p=v.base+256;ck(cuMemsetD8_v2(v.base,0xa5,n+512));ck(cuMemcpyHtoD_v2(v.p,v.initial.data(),n));buffers[b["key"]]=std::move(v);
  }
  std::vector<Launch> launches;
  for(auto l:net["launches"]){Launch v;v.meta=l;std::string id=l["program"];
   if(!modules.count(id)){CUmodule m;auto p=pack.parent_path()/manifest["programs"][id]["file"].get<std::string>();ck(cuModuleLoad(&m,p.string().c_str()));modules[id]=m;}
   ck(cuModuleGetFunction(&v.f,modules[id],l["name"].get<std::string>().c_str()));
   for(auto rule:manifest["launch_rules"]){if(rule.at("program")!=id)continue;if(rule.at("output")!=data["output"]||rule.at("network")!=nn)continue;if(rule.at("original_grid")!=l["grid"]||rule.at("original_block")!=l["block"])continue;v.meta["grid"]=rule.at("grid");v.meta["block"]=rule.at("block");v.meta["shared"]=rule.value("shared",int(l["shared"]));}
   for(auto a:l["args"]){Bytes bytes=unhex(a["hex"]);for(size_t off:a["pointers"]){uint64_t key;memcpy(&key,bytes.data()+off,8);auto p=buffers.at(key).p;memcpy(bytes.data()+off,&p,8);}v.args.push_back(std::move(bytes));}launches.push_back(std::move(v));
  }
  for(auto&l:launches)for(auto&b:l.args)l.argv.push_back(b.data());
  auto launch=[&](size_t i){auto&l=launches.at(i);auto g=l.meta["grid"],b=l.meta["block"];ck(cuLaunchKernel(l.f,g[0],g[1],g[2],b[0],b[1],b[2],l.meta["shared"],stream,l.argv.data(),0));};
  auto reset=[&](){for(auto&[key,b]:buffers)if(b.meta["kind"]!="weights")ck(cuMemcpyHtoD_v2(b.p,b.initial.data(),b.initial.size()));};
  size_t first=0,last=launches.size();bool single=opt.count("--program");
  if(single){int occurrence=opt.count("--occurrence")?std::stoi(opt["--occurrence"]):0;bool found=false;for(size_t i=0;i<last;i++)if(launches[i].meta["program"]==opt["--program"]&&occurrence--==0){first=i;found=true;break;}if(!found){for(auto&[key,b]:buffers)ck(cuMemFree_v2(b.base));continue;}last=first+1;
   if(opt.count("--input-capture")){auto cap=json(fs::path(opt["--input-capture"])/"capture.json");if(cap["fixture_sha256"]!=result["fixture_sha256"]||cap["network"]!=nn||cap["sequence"]!=first)throw std::runtime_error("capture identity");for(auto&[key,b]:buffers){auto f=fs::path(opt["--input-capture"])/(std::to_string(key)+".bin");if(b.meta["kind"]!="weights"){verify(f,cap.at("hashes").at(std::to_string(key)));b.initial=read(f);if(b.initial.size()!=b.meta["bytes"])throw std::runtime_error("capture size");}}reset();}
   else {for(size_t i=0;i<first;i++)launch(i);ck(cuCtxSynchronize());for(auto&[key,b]:buffers)if(b.meta["kind"]!="weights")ck(cuMemcpyDtoH_v2(b.initial.data(),b.p,b.initial.size()));}
   if(opt.count("--capture")){fs::path cap=opt["--capture"];fs::create_directories(cap);J hashes=J::object();for(auto&[key,b]:buffers)if(b.meta["kind"]!="weights"){write(cap/(std::to_string(key)+".bin"),b.initial);hashes[std::to_string(key)]=sha(b.initial);}save(cap/"capture.json",J{{"hashes",hashes},{"fixture_sha256",result["fixture_sha256"]},{"pack_sha256",result["pack_sha256"]},{"network",nn},{"sequence",first}});}
  }
  // A bare chain graph measures throughput; a separate instrumented graph measures dispatch edges.
  auto graph=[&](bool instrument,std::vector<CUevent>&ev){CUgraph g;CUgraphExec e;ck(cuStreamBeginCapture(stream,CU_STREAM_CAPTURE_MODE_GLOBAL));for(size_t i=first;i<last;i++){if(instrument)ck(cuEventRecordWithFlags(ev[i-first],stream,CU_EVENT_RECORD_EXTERNAL));launch(i);}if(instrument)ck(cuEventRecordWithFlags(ev.back(),stream,CU_EVENT_RECORD_EXTERNAL));ck(cuStreamEndCapture(stream,&g));ck(cuGraphInstantiateWithFlags(&e,g,0));ck(cuGraphDestroy(g));return e;};
  std::vector<CUevent> edges(last-first+1);for(auto&e:edges)ck(cuEventCreate(&e,0));CUgraphExec bare=graph(false,edges);CUevent start,stop;ck(cuEventCreate(&start,0));ck(cuEventCreate(&stop,0));
  std::vector<float> chain;std::vector<std::vector<float>> per(last-first);
  float warmMs=0; int warmRuns=0; while(warmMs<200){reset();ck(cuEventRecord(start,stream));ck(cuGraphLaunch(bare,stream));ck(cuEventRecord(stop,stream));ck(cuEventSynchronize(stop));float ms;ck(cuEventElapsedTime(&ms,start,stop));warmMs+=ms;warmRuns++;if(warmRuns>10000)throw std::runtime_error("warmup budget");}
  for(int rep=0;rep<repeats;rep++){reset();ck(cuEventRecord(start,stream));ck(cuGraphLaunch(bare,stream));ck(cuEventRecord(stop,stream));ck(cuEventSynchronize(stop));float ms;ck(cuEventElapsedTime(&ms,start,stop));if(rep>=0)chain.push_back(ms);}
  J nr={{"network",nn},{"warmup_gpu_ms",warmMs},{"warmup_runs",warmRuns},{"chain_ms",median(chain)},{"chain_samples_ms",chain},{"dispatches",J::array()},{"outputs",J::array()},{"single",single}};
  for(int rep=-1;rep<repeats;rep++){reset();for(size_t i=first;i<last;i++){ck(cuEventRecord(edges[i-first],stream));launch(i);}ck(cuEventRecord(edges.back(),stream));ck(cuEventSynchronize(edges.back()));if(rep>=0)for(size_t i=0;i<per.size();i++){float ms;ck(cuEventElapsedTime(&ms,edges[i],edges[i+1]));per[i].push_back(ms);}}
  for(size_t i=first;i<last;i++){auto l=launches[i].meta;l.erase("args");l["sequence"]=i;l["median_ms"]=median(per[i-first]);nr["dispatches"].push_back(l);std::cout<<nn<<" sequence="<<i<<" program="<<l["program"]<<" ms="<<l["median_ms"]<<"\n";}
  std::set<uint64_t> touched;if(single)for(auto a:net["launches"][first]["args"])for(size_t off:a["pointers"]){auto b=unhex(a["hex"]);uint64_t key;memcpy(&key,b.data()+off,8);touched.insert(key);}
  for(auto&[key,b]:buffers){size_t n=b.initial.size();Bytes guard(256);ck(cuMemcpyDtoH_v2(guard.data(),b.base,256));if(std::any_of(guard.begin(),guard.end(),[](auto x){return x!=0xa5;}))throw std::runtime_error("prefix guard "+std::to_string(key));ck(cuMemcpyDtoH_v2(guard.data(),b.p+n,256));if(std::any_of(guard.begin(),guard.end(),[](auto x){return x!=0xa5;}))throw std::runtime_error("suffix guard "+std::to_string(key));
   if(b.meta["kind"]!="weights"&&(opt.count("--intermediates")||(!single&&b.meta.value("role","")=="output")||(single&&touched.count(key)))){Bytes bytes(n);ck(cuMemcpyDtoH_v2(bytes.data(),b.p,n));std::string fn=nn+"-"+std::to_string(key)+".bin";write(out/fn,bytes);nr["outputs"].push_back(J{{"file",fn},{"key",key},{"bytes",n},{"sha256",sha(bytes)},{"role",b.meta.value("role",std::string("scratch"))}});}
  }
  std::cout<<nn<<" chain_ms="<<nr["chain_ms"]<<"\n";result["networks"].push_back(nr);
  ck(cuGraphExecDestroy(bare));for(auto e:edges)ck(cuEventDestroy(e));ck(cuEventDestroy(start));ck(cuEventDestroy(stop));for(auto&[key,b]:buffers)ck(cuMemFree_v2(b.base));
 }
 if(result["networks"].empty())throw std::runtime_error("no matching dispatch");save(out/"result.json",result);return 0;
}catch(const std::exception&e){std::cerr<<"FAIL "<<e.what()<<"\n";return 1;}}
