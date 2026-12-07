// Appended to Logging.swift by verify-logging.py so file handles stay test-only.
let testDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let testLog = testDirectory.appendingPathComponent("extension.log")
let scenario = CommandLine.arguments[2]
switch scenario {
case "rotation":
    extensionLog("initial")
    for index in 0..<5 {
        extensionLog(String(repeating: "x", count: 1_024 * 1_024))
        extensionLog("rotation-\(index)")
        extensionLog("after-\(index)")
        let content = try String(contentsOf: testLog, encoding: .utf8)
        precondition(content.contains("after-\(index)"))
    }
    let files = try FileManager.default.contentsOfDirectory(atPath: testDirectory.path)
    precondition(Set(files) == Set(["extension.log", "extension.1.log", "extension.2.log"]))
case "concurrent":
    // More than one rotation, but less than retention capacity: every record must survive.
    DispatchQueue.concurrentPerform(iterations: 16) { worker in
        for index in 0..<100 {
            extensionLog("record-\(worker)-\(index) " + String(repeating: "x", count: 1400))
        }
    }
    let files = try FileManager.default.contentsOfDirectory(at: testDirectory, includingPropertiesForKeys: nil)
    let lines = try files.flatMap { try String(contentsOf: $0, encoding: .utf8).split(separator: "\n").map(String.init) }
    precondition(lines.count == 1600)
    let records = lines.map { String($0.split(separator: " ")[1]) }
    precondition(Set(records).count == 1600)
    precondition(lines.allSatisfy { $0.hasSuffix(String(repeating: "x", count: 1400)) })
case "open-failure":
    try FileManager.default.createDirectory(at: testLog, withIntermediateDirectories: false)
    extensionLog("cannot open directory")
    try FileManager.default.removeItem(at: testLog)
    extensionLog("recovered")
    let recovered = try String(contentsOf: testLog, encoding: .utf8)
    precondition(recovered.contains("recovered"))
case "write-failure":
    extensionLog("initial")
    // A read-only handle permits seeking but forces the write itself to fail.
    logLock.withLock { handle in
        try? handle?.close()
        handle = try! FileHandle(forReadingFrom: testLog)
    }
    extensionLog("write must fail safely")
    extensionLog("recovered")
    let recovered = try String(contentsOf: testLog, encoding: .utf8)
    precondition(recovered.contains("recovered"))
default:
    fatalError("Unknown scenario")
}
print("PASS: \(scenario)")
