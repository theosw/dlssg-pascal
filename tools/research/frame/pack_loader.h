// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "json.hpp"
#include "canonical.h"
#include <array>
#include <stdexcept>
using Json=nlohmann::json;
static bool nativeReference=false;
static unsigned outputWidth=1920,outputHeight=1080,repeatCount=8;
static std::filesystem::path outputDir;
static Json manifest, results, frameLaunches;
static std::string packFingerprint;
struct EntryInfo {unsigned parameterBytes=0,shared=0;std::array<unsigned,3> required{},maximum{};Json parameters=Json::array();};
static std::map<unsigned,std::map<std::string,EntryInfo>> compiled;
static std::map<unsigned,std::vector<unsigned char>> replacements;
static void Require(bool good,const std::string& why){if(!good)throw std::runtime_error(why);}
static void Bounds(const EntryInfo& e,const std::array<unsigned,3>& b,unsigned dynamic){
 auto threads=(unsigned long long)b[0]*b[1]*b[2];Require(threads&&threads<=1024&&b[0]<=1024&&b[1]<=1024&&b[2]<=64,"illegal block");
 if(e.required[0])Require(b==e.required,"compiled reqntid mismatch");
 if(e.maximum[0])Require(threads<=(unsigned long long)e.maximum[0]*e.maximum[1]*e.maximum[2],"compiled maxntid mismatch");
 Require((unsigned long long)e.shared+dynamic<=49152,"shared memory bound");
}
template<class T>static T Get(const std::vector<unsigned char>& b,size_t at){Require(at<=b.size()&&sizeof(T)<=b.size()-at,"truncated ELF");T v;memcpy(&v,b.data()+at,sizeof(v));return v;}
static std::map<std::string,EntryInfo> Inspect(const std::vector<unsigned char>& b){
 Require(b.size()>=64&&!memcmp(b.data(),"\x7f" "ELF\x02\x01",6)&&Get<unsigned short>(b,18)==190&&(Get<unsigned>(b,48)&255)==61,"not an SM61 CUDA ELF");
 auto sh=Get<unsigned long long>(b,40);auto count=Get<unsigned short>(b,60),names=Get<unsigned short>(b,62);
 Require(Get<unsigned short>(b,58)==64&&names<count&&sh<=b.size()&&size_t(count)*64<=b.size()-sh,"ELF sections");
 auto namesAt=Get<unsigned long long>(b,sh+names*64+24),namesSize=Get<unsigned long long>(b,sh+names*64+32);
 Require(namesAt<=b.size()&&namesSize<=b.size()-namesAt,"ELF names");std::map<std::string,EntryInfo> out;std::map<std::string,unsigned> shared;
 for(unsigned s=0;s<count;++s){auto row=sh+s*64;auto ni=Get<unsigned>(b,row);Require(ni<namesSize,"section name offset");auto first=(const char*)b.data()+namesAt+ni;auto end=(const char*)memchr(first,0,namesSize-ni);Require(end,"unterminated section");std::string name(first,end);auto off=Get<unsigned long long>(b,row+24),sz=Get<unsigned long long>(b,row+32);
  if(name.starts_with(".nv.shared.")){shared[name.substr(11)]=(unsigned)sz;continue;}
  if(!name.starts_with(".nv.info."))continue;
  Require(off<=b.size()&&sz<=b.size()-off,"ELF info bounds");auto& e=out[name.substr(9)];std::map<unsigned,Json> parameters;
  for(size_t p=off;p<off+sz;){Require(p+4<=off+sz,"ELF attribute header");auto fmt=b[p],attr=b[p+1];auto val=Get<unsigned short>(b,p+2);size_t length=fmt==4?val:0;Require(fmt>=1&&fmt<=4&&p+4+length<=off+sz,"ELF attribute size");
   if(attr==0x19){Require(fmt==3,"parameter size format");e.parameterBytes=val;}
   if(attr==0x17){Require(fmt==4&&length==12,"parameter info format");auto ordinal=Get<unsigned short>(b,p+8),offset=Get<unsigned short>(b,p+10);auto size=Get<unsigned>(b,p+12)>>18;Require(!parameters.contains(ordinal),"duplicate parameter");parameters[ordinal]={offset,size};}
   if(attr==0x05||attr==0x10){Require(fmt==4&&length==12,"compiled launch-bound format");auto& dims=attr==0x05?e.maximum:e.required;for(int d=0;d<3;++d)dims[d]=Get<unsigned>(b,p+4+4*d);}
   p+=4+length;
  }
  for(auto& [ordinal,param]:parameters){Require(ordinal==e.parameters.size(),"parameter ordinal gap");e.parameters.push_back(param);}
 }
 for(auto& [name,e]:out)e.shared=shared[name];Require(!out.empty(),"no compiled entries");return out;
}
static std::vector<unsigned char> Wrap(const std::vector<unsigned char>& b){
 std::vector<unsigned char> out(80+b.size());auto put=[&]<class T>(size_t at,T v){memcpy(out.data()+at,&v,sizeof(v));};
 put(0,0xba55ed50u);put(4,0x00100001u);put(8,(unsigned long long)b.size()+64);put(16,0x01010002u);put(20,64u);put(24,(unsigned long long)b.size());put(40,0x00010007u);put(44,61u);put(56,0x41ull);memcpy(out.data()+80,b.data(),b.size());return out;
}
static void LoadPack(const std::filesystem::path& file,const std::filesystem::path& baseline){
 auto bytes=Read(file);packFingerprint=Sha(bytes);manifest=Json::parse(bytes);Require(manifest.at("format")=="TRPDLSSG-HC1"&&manifest.at("arch")==61&&manifest.at("provider_sha256")=="ff6e90eb78b827927dff5b4ecc6b1c870c2e9bca29ed9f48c7d348cc9e170b82","pack identity");
 Require(manifest.at("programs").size()==71,"program coverage");
 for(auto& [id,expected]:canonical.items()){
  auto& p=manifest.at("programs").at(id);Require(p.at("entries")==expected.at("entries")&&p.at("abi")==expected.at("abi"),"manifest entry/ABI mismatch "+id);
  std::filesystem::path rel=p.at("file").get<std::string>();Require(!rel.is_absolute(),"absolute cubin path");for(auto& part:rel)Require(part!="..","escaping cubin path");auto blob=Read(file.parent_path()/rel);Require(Sha(blob)==p.at("sha256").get<std::string>(),"cubin hash mismatch "+id);auto info=Inspect(blob);
  auto original=Read(baseline/(id+".cubin"));Require(Sha(original)==expected.at("sha256").get<std::string>(),"baseline contract hash");auto originalInfo=Inspect(original);Require(info.size()==originalInfo.size(),"compiled entry count "+id);
  for(auto& [name,e]:info){auto it=originalInfo.find(name);Require(it!=originalInfo.end()&&e.parameterBytes==it->second.parameterBytes&&e.parameters==it->second.parameters,"compiled ABI mismatch "+id+" "+name);}
  if(id!="temporal-final"){unsigned index=std::stoul(id);compiled[index]=std::move(info);replacements[index]=Wrap(blob);}
 }
 Require(manifest.at("launch_rules").is_array(),"rules must be array");
 for(auto& rule:manifest.at("launch_rules")){
  auto id=rule.at("program").get<std::string>();Require(id!="temporal-final"&&canonical.contains(id),"unsupported rule program");unsigned pid=std::stoul(id);auto network=pid<14?"DL2":pid<39?"DL1":"utility";
  Require(rule.at("network")==network,"rule network");Require(rule.at("output")==Json({1920,1080})||rule.at("output")==Json({2560,1440}),"rule output resolution");
  for(auto key:{"grid","block","original_grid","original_block"}){auto& d=rule.at(key);Require(d.is_array()&&d.size()==3,"rule dimensions");for(auto& x:d)Require(x.is_number_integer()&&x.get<long long>()>0&&x.get<long long>()<=2147483647,"rule dimension value");}
  auto& b=rule.at("block");for(auto& [name,e]:compiled.at(pid))Bounds(e,{b[0],b[1],b[2]},rule.value("shared",0u));
 }
 printf("PACK sha256=%s programs=71 rules=%zu compiled ABI/bounds inspected\n",packFingerprint.c_str(),manifest["launch_rules"].size());
}
