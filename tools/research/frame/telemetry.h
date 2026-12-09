// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
static Json Telemetry(){
 static HMODULE nvml=LoadLibraryW(L"nvml.dll");static void* device=nullptr;static bool tried=false;
 Json out=Json::object();if(!nvml)return out;
 if(!tried){tried=true;auto init=(int(*)())GetProcAddress(nvml,"nvmlInit_v2");auto get=(int(*)(unsigned,void**))GetProcAddress(nvml,"nvmlDeviceGetHandleByIndex_v2");if(!init||!get||init()||get(0,&device))device=nullptr;}
 if(!device)return out;auto clock=(int(*)(void*,unsigned,unsigned*))GetProcAddress(nvml,"nvmlDeviceGetClockInfo");unsigned value;
 if(clock&&!clock(device,1,&value))out["sm_mhz"]=value;if(clock&&!clock(device,2,&value))out["memory_mhz"]=value;
 auto state=(int(*)(void*,unsigned*))GetProcAddress(nvml,"nvmlDeviceGetPerformanceState");if(state&&!state(device,&value))out["pstate"]=value;
 return out;
}
