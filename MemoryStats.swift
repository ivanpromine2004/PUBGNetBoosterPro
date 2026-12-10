import Foundation
import MachO
import UIKit

struct MemorySnapshot {
    var systemFreeMB: Double
    var systemUsedMB: Double
    var appMB: Double
    var totalRAMMB: Double
    
    var usedPercentage: Int {
        guard totalRAMMB > 0 else { return 0 }
        let percent = (systemUsedMB / totalRAMMB) * 100
        return min(max(Int(percent.rounded()), 0), 100)
    }
    
    var progress: Double {
        guard totalRAMMB > 0 else { return 0 }
        return min(max(systemUsedMB / totalRAMMB, 0.0), 1.0)
    }
    
    static func formatMB(_ mb: Double) -> String {
        if mb >= 1024 {
            return String(format: "%.1f GB", mb / 1024.0)
        } else {
            return String(format: "%.0f MB", mb)
        }
    }
}

struct DeviceInfo {
    let modelIdentifier: String
    let systemName: String
    let systemVersion: String
    let processorCount: Int
    let totalRAM: String
    let uptime: String
    let batteryLevel: String
    let totalStorage: String
    let freeStorage: String
}

enum MemoryStats {
    static func snapshot() -> MemorySnapshot {
        let sys = systemMemory()
        let totalMB = Double(ProcessInfo.processInfo.physicalMemory) / 1_048_576
        return MemorySnapshot(
            systemFreeMB: sys.free,
            systemUsedMB: sys.used,
            appMB: appMemoryMB(),
            totalRAMMB: totalMB
        )
    }

    static func systemMemory() -> (free: Double, used: Double) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, 0) }
        let page = Double(vm_kernel_page_size) / 1_048_576
        // Свободная + неактивная память для более точного отображения на iOS
        let free = Double(stats.free_count + stats.inactive_count) * page
        let used = Double(stats.active_count + stats.wire_count + stats.compressor_page_count) * page
        return (free, used)
    }

    static func appMemoryMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kerr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return 0 }
        return Double(info.resident_size) / 1_048_576
    }

    static func freeOwnCaches() {
        URLCache.shared.removeAllCachedResponses()
    }
    
    static func getDeviceInfo() -> DeviceInfo {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let device = UIDevice.current
        
        // Идентификатор модели (например, iPhone16,1)
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineMirror = Mirror(reflecting: systemInfo.machine)
        let identifier = machineMirror.children.reduce("") { identifier, element in
            guard let value = element.value as? Int8, value != 0 else { return identifier }
            return identifier + String(UnicodeScalar(UInt8(value)))
        }
        
        // Аптайм
        let uptimeSec = Int(ProcessInfo.processInfo.systemUptime)
        let hours = uptimeSec / 3600
        let minutes = (uptimeSec % 3600) / 60
        let uptimeStr = "\(hours)ч \(minutes)м"
        
        // Батарея
        let bat = device.batteryLevel
        let batStr = bat < 0 ? "Неизвестно" : "\(Int(bat * 100))%"
        
        // Хранилище
        let (totalDisk, freeDisk) = diskSpace()
        
        return DeviceInfo(
            modelIdentifier: identifier,
            systemName: device.systemName,
            systemVersion: device.systemVersion,
            processorCount: ProcessInfo.processInfo.processorCount,
            totalRAM: MemorySnapshot.formatMB(Double(ProcessInfo.processInfo.physicalMemory) / 1_048_576),
            uptime: uptimeStr,
            batteryLevel: batStr,
            totalStorage: totalDisk,
            freeStorage: freeDisk
        )
    }
    
    private static func diskSpace() -> (String, String) {
        let fileURL = URL(fileURLWithPath: NSHomeDirectory() as String)
        do {
            let values = try fileURL.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
            let total = Double(values.volumeTotalCapacity ?? 0) / 1_073_741_824
            let free = Double(values.volumeAvailableCapacityForImportantUsage ?? 0) / 1_073_741_824
            return (String(format: "%.0f GB", total), String(format: "%.1f GB", free))
        } catch {
            return ("—", "—")
        }
    }
}
