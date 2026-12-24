import Foundation
import UIKit
func marsSave(_ object:Any,_ path:URL) throws {
    try JSONSerialization.data(withJSONObject:object).write(to:path,options:.atomic)
}
func marsMachine()->String {
    var system=utsname()
    uname(&system)
    return withUnsafeBytes(of:&system.machine){ String(decoding:$0.prefix(while:{$0 != 0}),as:UTF8.self) }
}
func marsIdentify(_ dir:URL)throws {
    let pl=Bundle.main.infoDictionary!
    let m=try JSONSerialization.jsonObject(with:Data(contentsOf:dir.appendingPathComponent("unrecorded.json"))) as! [String:Any]
    #if targetEnvironment(simulator)
    let hardware=false
    #else
    let hardware=true
    #endif
    let info:[String:Any]=["bundle":pl["MarsLabBundle"]!,"runtimeBundle":Bundle.main.bundleIdentifier ?? "",
      "build":pl["CFBundleVersion"]!,"version":pl["CFBundleShortVersionString"]!,
      "source":pl["MarsLabSource"]!,"line":pl["MarsLabLine"]!,"token":pl["MarsLabTicket"]!,
      "device":m["device"]!,"machine":marsMachine(),"os":UIDevice.current.systemVersion,
      "passes":2,"real":hardware,"measurement":pl["MarsLabClock"]!]
    try marsSave(info,dir.appendingPathComponent("identity.json"))
}

// SPDX-License-Identifier: AGPL-3.0-only
// Only included in the isolated Game Loop lab binary. The timed pass has already ended.
import Foundation
import UIKit
import AVFoundation
import ImageIO

private enum ClipProblem: Error { case invalidFrames, writerUnavailable, noFrame }
private func makeDeviceMovie(_ directory: URL, _ recording: URL) throws {
    let metadata = try Data(contentsOf:directory.appendingPathComponent("capture-index.json"))
    guard let object=try JSONSerialization.jsonObject(with:metadata) as? [String:Any],
          let frames=object["frames"] as? [[NSNumber]], frames.count>2 else { throw ClipProblem.invalidFrames }
    let reader=try FileHandle(forReadingFrom:recording)
    defer {try? reader.close()}
    let video=directory.appendingPathComponent("iPhone-run.mp4")
    let writer=try AVAssetWriter(outputURL:video,fileType:.mp4)
    let input=AVAssetWriterInput(mediaType:.video,outputSettings:[
        AVVideoCodecKey:AVVideoCodecType.h264, AVVideoWidthKey:1280,AVVideoHeightKey:720,
        AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:8_500_000]
    ])
    input.expectsMediaDataInRealTime=false
    let adapter=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
        kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String:1280,kCVPixelBufferHeightKey as String:720])
    guard writer.canAdd(input) else {throw ClipProblem.writerUnavailable}
    writer.add(input)
    guard writer.startWriting() else {throw ClipProblem.writerUnavailable}
    writer.startSession(atSourceTime:.zero)
    let stop=Date().addingTimeInterval(35)
    do {
        for pair in frames {
            guard pair.count>=2 else {throw ClipProblem.invalidFrames}
            while !input.isReadyForMoreMediaData {
                if writer.status != .writing || Date()>stop {throw ClipProblem.writerUnavailable}
                Thread.sleep(forTimeInterval:0.005)
            }
            try autoreleasepool {
                guard let bytes=try reader.read(upToCount:pair[1].intValue),
                      let data=CGImageSourceCreateWithData(bytes as CFData,nil),
                      let image=CGImageSourceCreateImageAtIndex(data,0,nil),
                      let pool=adapter.pixelBufferPool else {throw ClipProblem.noFrame}
                var p:CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil,pool,&p)
                guard let pixel=p else {throw ClipProblem.noFrame}
                CVPixelBufferLockBaseAddress(pixel,[])
                let bitmap=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                guard let ctx=CGContext(data:CVPixelBufferGetBaseAddress(pixel),width:1280,height:720,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(pixel),space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:bitmap) else {
                    CVPixelBufferUnlockBaseAddress(pixel,[]);throw ClipProblem.noFrame
                }
                ctx.setFillColor(CGColor(gray:0,alpha:1))
                ctx.fill(CGRect(x:0,y:0,width:1280,height:720))
                let scale=min(1280.0/CGFloat(image.width),720.0/CGFloat(image.height))
                let w=scale*CGFloat(image.width),h=scale*CGFloat(image.height)
                ctx.draw(image,in:CGRect(x:(1280-w)/2,y:(720-h)/2,width:w,height:h))
                CVPixelBufferUnlockBaseAddress(pixel,[])
                let ts=CMTime(value:pair[0].int64Value,timescale:1_000_000)
                if !adapter.append(pixel,withPresentationTime:ts) {throw ClipProblem.writerUnavailable}
            }
        }
        input.markAsFinished()
        let done=DispatchSemaphore(value:0)
        writer.finishWriting{done.signal()}
        guard done.wait(timeout:.now()+16) == .success && writer.status == .completed else {throw ClipProblem.writerUnavailable}
    }catch{
        if writer.status == .writing {writer.cancelWriting()}
        try? FileManager.default.removeItem(at:video)
        throw error
    }
}
private func collectGameLoop(_ folder: URL, _ results:URL){
    DispatchQueue.global(qos:.userInitiated).async{
        let frames=folder.appendingPathComponent("six-car.mjpg")
        do {
            try makeDeviceMovie(results,frames)
        }catch{
            print("NL_MOVIE_ERROR",error)
            try? FileManager.default.moveItem(at:frames,to:results.appendingPathComponent("six-car.mjpg"))
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+2.0){
            UIApplication.shared.open(URL(string:"firebase-game-loop-complete://")!,options:[:])
        }
    }
}

// Call from the lab build only, after both passes have finished writing.
@_cdecl("finishRecordedGameLoop")
public func finishRecordedGameLoop() {
    let folder=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
    try! marsIdentify(folder.appendingPathComponent("GameLoopResults"))
    collectGameLoop(folder,folder.appendingPathComponent("GameLoopResults",isDirectory:true))
}

import Foundation
@_cdecl("mars_lab_init")
public func mars_lab_init(){
    DispatchQueue.main.async{
        let root=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
        let flag=root.appendingPathComponent("mars-ready")
        try? FileManager.default.removeItem(at:flag)
        Timer.scheduledTimer(withTimeInterval:0.5,repeats:true){timer in
            if FileManager.default.fileExists(atPath:flag.path){
                timer.invalidate()
                try? FileManager.default.removeItem(at:flag)
                finishRecordedGameLoop()
            }
        }
    }
}


// 量測包專用：每秒記一次記憶體用量、機身溫度等級、低耗電模式。全部在背景佇列，不占主執行緒。
private var riftSamples:[[Double]]=[]
private var riftTimer:DispatchSourceTimer?
private func riftFootprint()->Double{
    var info=task_vm_info_data_t()
    var count=mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size/MemoryLayout<natural_t>.size)
    let result=withUnsafeMutablePointer(to:&info){
        $0.withMemoryRebound(to:integer_t.self,capacity:Int(count)){
            task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&count)
        }
    }
    return result==KERN_SUCCESS ? Double(info.phys_footprint)/1048576.0 : -1.0
}
@_cdecl("rift_lab_watch")
public func rift_lab_watch(){
    let begin=Date()
    let timer=DispatchSource.makeTimerSource(queue:DispatchQueue(label:"rift.lab.watch",qos:.utility))
    timer.schedule(deadline:.now()+1.0,repeating:1.0)
    timer.setEventHandler{
        let state=ProcessInfo.processInfo
        riftSamples.append([Date().timeIntervalSince(begin),riftFootprint(),Double(state.thermalState.rawValue),state.isLowPowerModeEnabled ? 1.0 : 0.0])
        let folder=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("GameLoopResults",isDirectory:true)
        guard FileManager.default.fileExists(atPath:folder.path) else {return}
        let report:[String:Any]=["columns":["seconds","footprint_mb","thermal_0_to_3","low_power"],"samples":riftSamples]
        if let data=try? JSONSerialization.data(withJSONObject:report){
            try? data.write(to:folder.appendingPathComponent("native.json"),options:.atomic)
        }
    }
    timer.resume()
    riftTimer=timer
}
