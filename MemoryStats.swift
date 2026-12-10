import Foundation
import MachO

struct MemorySnapshot {
    var systemFreeMB: Double
    var systemUsedMB: Double
    var appMB: Double
}

enum MemoryStats {
    static func snapshot() -> MemorySnapshot {
        let sys = systemMemory()
        return MemorySnapshot(systemFreeMB: sys.free, systemUsedMB: sys.used, appMB: appMemoryMB())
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
        return (Double(stats.free_count) * page,
                Double(stats.active_count + stats.wire_count) * page)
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

    /// Освобождает то, что доступно самому приложению.
    static func freeOwnCaches() {
        URLCache.shared.removeAllCachedResponses()
        // Сюда добавьте сброс своих NSCache и картинок.
    }
}
