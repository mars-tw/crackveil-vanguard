// 由 Godot 的 iOS 外掛入口啟動。只轉送本次開機短碼，不收集玩家資料。
import os.log
import Darwin

@_cdecl("cv_start_log")
public func cv_start_log() {
    let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let trace = dir.appendingPathComponent("cvstart.log")
    let peak = dir.appendingPathComponent("cvpeak.log")
    try? FileManager.default.removeItem(at: trace)
    try? FileManager.default.removeItem(at: peak)
    let log = OSLog(subsystem: "tw.mars.crackveilvanguard", category: "startup")
    let timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "cv.start", qos: .utility))
    os_log("CV start", log: log, type: .default)
    var sent = 0
    var count = 0
    timer.schedule(deadline: .now(), repeating: .milliseconds(100), leeway: .milliseconds(20))
    timer.setEventHandler {
        count += 1
        if count > 9000 {
            timer.cancel()
            return
        }
        guard let data = try? Data(contentsOf: trace), data.count <= 4096,
              data.last == 10, let rows = String(data: data, encoding: .utf8) else { return }
        var usage = rusage()
        let rss = getrusage(RUSAGE_SELF, &usage) == 0 ? Int64(usage.ru_maxrss) : -1
        for line in rows.split(separator: "\n").dropFirst(sent) {
            sent += 1
            let code = String(line)
            guard code.range(of: #"^[ABMHX][0-9]{2} [0-9]{1,12} [0-9]{1,20}$"#, options: .regularExpression) != nil else { continue }
            os_log("CV %{public}@ %{public}lld", log: log, type: .default, code as NSString, rss)
            if code.hasPrefix("H9") || code.hasPrefix("X") {
                try? "\(rss)\n".write(to: peak, atomically: true, encoding: .utf8)
                timer.cancel()
                return
            }
        }
    }
    timer.resume()
}
