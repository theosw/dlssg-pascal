// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <wincodec.h>
static void SavePng(const std::filesystem::path& file,const std::vector<unsigned char>& pixels,unsigned w,unsigned h){
 ComPtr<IWICImagingFactory> factory;Require(SUCCEEDED(CoCreateInstance(CLSID_WICImagingFactory,nullptr,CLSCTX_INPROC_SERVER,IID_PPV_ARGS(&factory))),"WIC factory");
 ComPtr<IWICStream> stream;Require(SUCCEEDED(factory->CreateStream(&stream))&&SUCCEEDED(stream->InitializeFromFilename(file.c_str(),GENERIC_WRITE)),"PNG stream");
 ComPtr<IWICBitmapEncoder> encoder;Require(SUCCEEDED(factory->CreateEncoder(GUID_ContainerFormatPng,nullptr,&encoder))&&SUCCEEDED(encoder->Initialize(stream.Get(),WICBitmapEncoderNoCache)),"PNG encoder");
 ComPtr<IWICBitmapFrameEncode> frame;Require(SUCCEEDED(encoder->CreateNewFrame(&frame,nullptr))&&SUCCEEDED(frame->Initialize(nullptr))&&SUCCEEDED(frame->SetSize(w,h)),"PNG frame");
 WICPixelFormatGUID format=GUID_WICPixelFormat32bppBGRA;Require(SUCCEEDED(frame->SetPixelFormat(&format))&&IsEqualGUID(format,GUID_WICPixelFormat32bppBGRA),"RGBA PNG format");
 auto bgra=pixels;for(size_t i=0;i<bgra.size();i+=4)std::swap(bgra[i],bgra[i+2]);
 Require(SUCCEEDED(frame->WritePixels(h,w*4,(UINT)bgra.size(),bgra.data()))&&SUCCEEDED(frame->Commit())&&SUCCEEDED(encoder->Commit()),"PNG write");
}
