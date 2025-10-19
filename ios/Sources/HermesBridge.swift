import Foundation
import hermes

class HermesBridge {
    private var runtime: OpaquePointer?
    private var pageObject: JSIObject?
    private var eventHandlers: [String: JSIFunction] = [:]
    
    init() {
        runtime = HermesRuntimeCreate()
        setupGlobals()
    }
    
    deinit {
        if let rt = runtime {
            HermesRuntimeDestroy(rt)
        }
    }
    
    private func setupGlobals() {
        guard let rt = runtime else { return }
        
        // __CreatePage
        let createPageFn = JSIFunction(rt: rt, name: "__CreatePage", paramCount: 2) { [weak self] rt, args in
            guard args.count >= 2 else { return JSIValue.undefined(rt) }
            
            let obj = JSIObject(rt: rt)
            obj.setProperty("id", value: args[0])
            obj.setProperty("index", value: args[1])
            obj.setProperty("kind", value: JSIValue.string(rt, "page"))
            obj.setProperty("children", value: JSIValue.array(rt, []))
            
            self?.pageObject = obj
            return JSIValue.object(rt, obj)
        }
        JSIRuntime.setGlobalProperty(rt, "__CreatePage", value: JSIValue.function(rt, createPageFn))
        
        // __GetElementUniqueID
        let getIDFn = JSIFunction(rt: rt, name: "__GetElementUniqueID", paramCount: 1) { rt, args in
            guard args.count >= 1, let obj = args[0].asObject(rt) else {
                return JSIValue.undefined(rt)
            }
            return obj.getProperty("id")
        }
        JSIRuntime.setGlobalProperty(rt, "__GetElementUniqueID", value: JSIValue.function(rt, getIDFn))
        
        // __AddEvent
        let addEventFn = JSIFunction(rt: rt, name: "__AddEvent", paramCount: 4) { [weak self] rt, args in
            guard args.count >= 4,
                  let element = args[0].asObject(rt),
                  let handlerArg = args[3].asObject(rt),
                  handlerArg.isFunction(rt) else {
                return JSIValue.undefined(rt)
            }
            
            let eventId = UUID().uuidString
            let handler = JSIFunction(rt: rt, object: handlerArg)
            self?.eventHandlers[eventId] = handler
            
            element.setProperty("__eventId", value: JSIValue.string(rt, eventId))
            NSLog("[Event Registered] \(eventId)")
            
            return JSIValue.undefined(rt)
        }
        JSIRuntime.setGlobalProperty(rt, "__AddEvent", value: JSIValue.function(rt, addEventFn))
        
        // console.log
        let logFn = JSIFunction(rt: rt, name: "log", paramCount: 0) { rt, args in
            let strings = args.map { $0.toString(rt) ?? "" }
            print(strings.joined(separator: " "))
            return JSIValue.undefined(rt)
        }
        
        let consoleObj = JSIObject(rt: rt)
        consoleObj.setProperty("log", value: JSIValue.function(rt, logFn))
        JSIRuntime.setGlobalProperty(rt, "console", value: JSIValue.object(rt, consoleObj))
    }
    
    func execute() {
        guard let path = Bundle.main.path(forResource: "bundle", ofType: "hbc"),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let rt = runtime else {
            NSLog("❌ bundle.hbc not found or runtime unavailable")
            return
        }
        
        NSLog("✅ executing bundle.hbc (\(data.count) bytes)")
        
        data.withUnsafeBytes { buffer in
            guard let baseAddress = buffer.baseAddress else { return }
            
            let result = HermesRuntimeEvaluateJavaScriptFromBuffer(
                rt,
                baseAddress.assumingMemoryBound(to: UInt8.self),
                buffer.count,
                "bundle.hbc"
            )
            
            if result.error != nil {
                NSLog("❌ execution error")
            } else {
                NSLog("✅ bundle executed")
            }
        }
    }
    
    func getPageTree() -> [String: Any]? {
        guard let rt = runtime, let obj = pageObject else { return nil }
        return jsiObjectToDict(obj, runtime: rt)
    }
    
    func triggerEvent(_ elementId: String, withData data: [String: Any] = [:]) {
        guard let rt = runtime, let handler = eventHandlers[elementId] else { return }
        
        do {
            try handler.call(rt: rt, args: [])
            NSLog("✅ Event: \(elementId)")
        } catch {
            NSLog("❌ Event error: \(error)")
        }
    }
    
    private func jsiObjectToDict(_ obj: JSIObject, runtime rt: OpaquePointer) -> [String: Any] {
        var dict: [String: Any] = [:]
        let propNames = obj.getPropertyNames(rt)
        
        for i in 0..<propNames.count {
            guard let key = propNames[i].toString(rt) else { continue }
            let val = obj.getProperty(key)
            
            if let str = val.asString(rt) {
                dict[key] = str
            } else if let num = val.asNumber(rt) {
                dict[key] = num
            } else if let childObj = val.asObject(rt) {
                if childObj.isArray(rt) {
                    var arr: [[String: Any]] = []
                    let count = childObj.getProperty("length").asNumber(rt) ?? 0
                    for j in 0..<Int(count) {
                        if let item = childObj.getProperty(String(j)).asObject(rt) {
                            arr.append(jsiObjectToDict(item, runtime: rt))
                        }
                    }
                    dict[key] = arr
                } else {
                    dict[key] = jsiObjectToDict(childObj, runtime: rt)
                }
            }
        }
        
        return dict
    }
}

// JSI Wrappers (assuming C API bindings)
struct JSIValue {
    let ptr: OpaquePointer
    
    static func undefined(_ rt: OpaquePointer) -> JSIValue {
        JSIValue(ptr: JSIValueMakeUndefined(rt))
    }
    
    static func string(_ rt: OpaquePointer, _ str: String) -> JSIValue {
        JSIValue(ptr: JSIValueMakeString(rt, str))
    }
    
    static func array(_ rt: OpaquePointer, _ arr: [JSIValue]) -> JSIValue {
        JSIValue(ptr: JSIValueMakeArray(rt, arr.map { $0.ptr }))
    }
    
    static func object(_ rt: OpaquePointer, _ obj: JSIObject) -> JSIValue {
        JSIValue(ptr: obj.ptr)
    }
    
    static func function(_ rt: OpaquePointer, _ fn: JSIFunction) -> JSIValue {
        JSIValue(ptr: fn.ptr)
    }
    
    func asString(_ rt: OpaquePointer) -> String? {
        JSIValueToString(rt, ptr)
    }
    
    func asNumber(_ rt: OpaquePointer) -> Double? {
        JSIValueToNumber(rt, ptr)
    }
    
    func asObject(_ rt: OpaquePointer) -> JSIObject? {
        guard JSIValueIsObject(rt, ptr) else { return nil }
        return JSIObject(ptr: ptr)
    }
    
    func toString(_ rt: OpaquePointer) -> String? {
        JSIValueToString(rt, ptr)
    }
}

class JSIObject {
    let ptr: OpaquePointer
    
    init(rt: OpaquePointer) {
        ptr = JSIObjectMake(rt)
    }
    
    init(ptr: OpaquePointer) {
        self.ptr = ptr
    }
    
    func setProperty(_ key: String, value: JSIValue) {
        JSIObjectSetProperty(ptr, key, value.ptr)
    }
    
    func getProperty(_ key: String) -> JSIValue {
        JSIValue(ptr: JSIObjectGetProperty(ptr, key))
    }
    
    func getPropertyNames(_ rt: OpaquePointer) -> [JSIValue] {
        let arr = JSIObjectGetPropertyNames(rt, ptr)
        // Convert to Swift array
        return []
    }
    
    func isFunction(_ rt: OpaquePointer) -> Bool {
        JSIObjectIsFunction(rt, ptr)
    }
    
    func isArray(_ rt: OpaquePointer) -> Bool {
        JSIObjectIsArray(rt, ptr)
    }
}

class JSIFunction {
    let ptr: OpaquePointer
    
    init(rt: OpaquePointer, name: String, paramCount: Int, handler: @escaping (OpaquePointer, [JSIValue]) -> JSIValue) {
        ptr = JSIFunctionMakeFromHost(rt, name, paramCount, handler)
    }
    
    init(rt: OpaquePointer, object: JSIObject) {
        ptr = object.ptr
    }
    
    func call(rt: OpaquePointer, args: [JSIValue]) throws {
        JSIFunctionCall(rt, ptr, args.map { $0.ptr })
    }
}

struct JSIRuntime {
    static func setGlobalProperty(_ rt: OpaquePointer, _ key: String, value: JSIValue) {
        JSIRuntimeSetGlobalProperty(rt, key, value.ptr)
    }
}

// C API declarations (map to actual Hermes API)
@_silgen_name("HermesRuntimeCreate")
func HermesRuntimeCreate() -> OpaquePointer

@_silgen_name("HermesRuntimeDestroy")
func HermesRuntimeDestroy(_ rt: OpaquePointer)

@_silgen_name("HermesRuntimeEvaluateJavaScriptFromBuffer")
func HermesRuntimeEvaluateJavaScriptFromBuffer(_ rt: OpaquePointer, _ buffer: UnsafePointer<UInt8>, _ size: Int, _ name: String) -> (value: OpaquePointer?, error: OpaquePointer?)

@_silgen_name("JSIValueMakeUndefined")
func JSIValueMakeUndefined(_ rt: OpaquePointer) -> OpaquePointer

@_silgen_name("JSIValueMakeString")
func JSIValueMakeString(_ rt: OpaquePointer, _ str: String) -> OpaquePointer

@_silgen_name("JSIValueMakeArray")
func JSIValueMakeArray(_ rt: OpaquePointer, _ arr: [OpaquePointer]) -> OpaquePointer

@_silgen_name("JSIValueIsObject")
func JSIValueIsObject(_ rt: OpaquePointer, _ val: OpaquePointer) -> Bool

@_silgen_name("JSIValueToString")
func JSIValueToString(_ rt: OpaquePointer, _ val: OpaquePointer) -> String?

@_silgen_name("JSIValueToNumber")
func JSIValueToNumber(_ rt: OpaquePointer, _ val: OpaquePointer) -> Double?

@_silgen_name("JSIObjectMake")
func JSIObjectMake(_ rt: OpaquePointer) -> OpaquePointer

@_silgen_name("JSIObjectSetProperty")
func JSIObjectSetProperty(_ obj: OpaquePointer, _ key: String, _ val: OpaquePointer)

@_silgen_name("JSIObjectGetProperty")
func JSIObjectGetProperty(_ obj: OpaquePointer, _ key: String) -> OpaquePointer

@_silgen_name("JSIObjectGetPropertyNames")
func JSIObjectGetPropertyNames(_ rt: OpaquePointer, _ obj: OpaquePointer) -> OpaquePointer

@_silgen_name("JSIObjectIsFunction")
func JSIObjectIsFunction(_ rt: OpaquePointer, _ obj: OpaquePointer) -> Bool

@_silgen_name("JSIObjectIsArray")
func JSIObjectIsArray(_ rt: OpaquePointer, _ obj: OpaquePointer) -> Bool

@_silgen_name("JSIFunctionMakeFromHost")
func JSIFunctionMakeFromHost(_ rt: OpaquePointer, _ name: String, _ paramCount: Int, _ handler: @escaping (OpaquePointer, [JSIValue]) -> JSIValue) -> OpaquePointer

@_silgen_name("JSIFunctionCall")
func JSIFunctionCall(_ rt: OpaquePointer, _ fn: OpaquePointer, _ args: [OpaquePointer])

@_silgen_name("JSIRuntimeSetGlobalProperty")
func JSIRuntimeSetGlobalProperty(_ rt: OpaquePointer, _ key: String, _ val: OpaquePointer)
