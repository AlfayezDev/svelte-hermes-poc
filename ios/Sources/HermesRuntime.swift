// ios/Sources/HermesRuntime.swift
import Foundation
import UIKit
import HermesCxx

class HermesRuntime {
    private let runtime: HermesRuntimeRef
    private var eventHandlers: [String: () -> Void] = [:]
    private var pageElement: HermesValueRef?
    private var callbackContexts: [UnsafeMutableRawPointer] = []
    
    init() {
        runtime = HermesRuntime_create()
        setupJSCallbacks()
    }
    
    deinit {
        if let pageElement = pageElement {
            HermesValue_destroy(pageElement)
        }
        HermesRuntime_destroy(runtime)
        for context in callbackContexts {
            context.deallocate()
        }
    }
    
    // MARK: - Setup
    
    private func setupJSCallbacks() {
        // __CreatePage callback
        registerCallback(name: "__CreatePage") { [weak self] args in
            guard let self = self,
                  args.count > 0,
                  let id = self.getStringFromValue(args[0]) else {
                return HermesValue_createUndefined()
            }
            
            let index = args.count > 1 ? Int(HermesValue_getNumber(args[1])) : 0
            
            // Create the page object
            let page = HermesValue_createObject()
            HermesValue_setObjectProperty(page, "id", HermesValue_createString(id))
            HermesValue_setObjectProperty(page, "index", HermesValue_createNumber(Double(index)))
            HermesValue_setObjectProperty(page, "kind", HermesValue_createString("page"))
            HermesValue_setObjectProperty(page, "children", HermesValue_createArray())
            HermesValue_setObjectProperty(page, "attributes", HermesValue_createObject())
            
            // Store reference to the page
            if let oldPage = self.pageElement {
                HermesValue_destroy(oldPage)
            }
            self.pageElement = page
            
            NSLog("[__CreatePage] id=%@, index=%d", id, index)
            
            // Return the page for JavaScript to use
            return page!
        }
        
        // __GetElementUniqueID callback
        registerCallback(name: "__GetElementUniqueID") { [weak self] args in
            guard args.count > 0 else {
                return HermesValue_createString("page-0")
            }
            
            let element = args[0]
            if HermesValue_getType(element) == HermesValueObject {
                if let idValue = HermesValue_getObjectProperty(element, "id"),
                   let id = self?.getStringFromValue(idValue) {
                    HermesValue_destroy(idValue)
                    NSLog("[__GetElementUniqueID] -> %@", id)
                    return HermesValue_createString(id)
                }
            }
            
            return HermesValue_createString("page-0")
        }
        
        // __AddEvent callback
        registerCallback(name: "__AddEvent") { [weak self] args in
            guard let self = self,
                  args.count >= 4 else {
                return HermesValue_createUndefined()
            }
            
            let element = args[0]
            let event = args.count > 1 ? self.getStringFromValue(args[1]) ?? "unknown" : "unknown"
            let name = args.count > 2 ? self.getStringFromValue(args[2]) ?? "unknown" : "unknown"
            let eventId = UUID().uuidString
            
            if HermesValue_getType(element) == HermesValueObject {
                let eventIdValue = HermesValue_createString(eventId)
                HermesValue_setObjectProperty(element, "__eventId", eventIdValue)
                HermesValue_destroy(eventIdValue)
            }
            
            NSLog("[__AddEvent] event=%@, name=%@, id=%@", event, name, eventId)
            
            self.eventHandlers[eventId] = { [weak self] in
                NSLog("[Event Triggered] %@", eventId)
                if let self = self {
                    var mutableArgs = [HermesValue_createString(eventId)]
                    if let result = HermesRuntime_callFunction(self.runtime, "triggerEvent", &mutableArgs, 1) {
                        HermesValue_destroy(result)
                    }
                    HermesValue_destroy(mutableArgs[0])
                }
            }
            
            return HermesValue_createUndefined()
        }
    }
    
    // MARK: - Helper Methods
    
    private class CallbackContext {
        let handler: ([HermesValueRef]) -> HermesValueRef
        init(handler: @escaping ([HermesValueRef]) -> HermesValueRef) {
            self.handler = handler
        }
    }
    
    private func registerCallback(name: String, handler: @escaping ([HermesValueRef]) -> HermesValueRef) {
        let context = UnsafeMutablePointer<CallbackContext>.allocate(capacity: 1)
        context.initialize(to: CallbackContext(handler: handler))
        callbackContexts.append(context)
        
        let callback: HermesHostFunction = { args, argCount, ctx in
            guard let ctx = ctx else {
                return HermesValue_createUndefined()
            }
            
            let context = ctx.assumingMemoryBound(to: CallbackContext.self).pointee
            var argArray: [HermesValueRef] = []
            
            if let args = args {
                for i in 0..<argCount {
                    if let arg = args.advanced(by: Int(i)).pointee {
                        argArray.append(arg)
                    }
                }
            }
            
            return context.handler(argArray)
        }
        
        HermesRuntime_registerHostFunction(runtime, name, callback, context)
    }
    
    private func getStringFromValue(_ value: HermesValueRef?) -> String? {
        guard let value = value,
              HermesValue_getType(value) == HermesValueString else { return nil }
        guard let cStr = HermesValue_getString(value) else { return nil }
        return String(cString: cStr)
    }
    
    private func hermesValueToDict(_ value: HermesValueRef?) -> [String: Any]? {
        guard let value = value,
              HermesValue_getType(value) == HermesValueObject else { return nil }
        
        var result: [String: Any] = [:]
        
        // Get known properties
        let properties = ["id", "index", "kind", "children", "attributes", "tagName", "data", "__eventId", "class", "src", "text"]
        
        for prop in properties {
            if let propValue = HermesValue_getObjectProperty(value, prop) {
                defer { HermesValue_destroy(propValue) }
                
                switch HermesValue_getType(propValue) {
                case HermesValueString:
                    if let str = HermesValue_getString(propValue) {
                        result[prop] = String(cString: str)
                    }
                case HermesValueNumber:
                    result[prop] = HermesValue_getNumber(propValue)
                case HermesValueBool:
                    result[prop] = HermesValue_getBool(propValue)
                case HermesValueArray:
                    result[prop] = hermesArrayToSwiftArray(propValue)
                case HermesValueObject:
                    result[prop] = hermesValueToDict(propValue) ?? [:]
                default:
                    break
                }
            }
        }
        
        return result
    }
    
    private func hermesArrayToSwiftArray(_ array: HermesValueRef) -> [[String: Any]] {
        var result: [[String: Any]] = []
        let length = HermesValue_getArrayLength(array)
        
        for i in 0..<length {
            if let element = HermesValue_getArrayElement(array, i) {
                defer { HermesValue_destroy(element) }
                if let dict = hermesValueToDict(element) {
                    result.append(dict)
                }
            }
        }
        
        return result
    }
    
    private func dictToHermesValue(_ dict: [String: Any]) -> HermesValueRef {
        let obj = HermesValue_createObject()
        
        for (key, value) in dict {
            var val: HermesValueRef?
            
            if let str = value as? String {
                val = HermesValue_createString(str)
            } else if let num = value as? Int {
                val = HermesValue_createNumber(Double(num))
            } else if let num = value as? Double {
                val = HermesValue_createNumber(num)
            } else if let bool = value as? Bool {
                val = HermesValue_createBool(bool)
            } else if let arr = value as? [[String: Any]] {
                val = arrayToHermesValue(arr)
            } else if let subDict = value as? [String: Any] {
                val = dictToHermesValue(subDict)
            } else if value is [Any] {
                val = HermesValue_createArray()
            }
            
            if let val = val {
                HermesValue_setObjectProperty(obj, key, val)
                HermesValue_destroy(val)
            }
        }
        
        return obj!
    }
    
    private func arrayToHermesValue(_ array: [[String: Any]]) -> HermesValueRef {
        let arr = HermesValue_createArray()
        
        for item in array {
            let itemValue = dictToHermesValue(item)
            HermesValue_appendArrayElement(arr, itemValue)
            HermesValue_destroy(itemValue)
        }
        
        return arr!
    }
    
    // MARK: - Public API
    
    func execute(from data: Data) {
        data.withUnsafeBytes { bytes in
            if let baseAddress = bytes.baseAddress {
                HermesRuntime_executeFromData(runtime, baseAddress.assumingMemoryBound(to: UInt8.self), data.count)
            }
        }
    }
    
    func getPageTree() -> [String: Any]? {
        // Try to get the global _page variable
        if let pageVal = HermesRuntime_getGlobalProperty(runtime, "_page") {
            defer { HermesValue_destroy(pageVal) }
            
            if HermesValue_getType(pageVal) == HermesValueObject {
                let tree = hermesValueToDict(pageVal)
                NSLog("📦 Page tree from global: %@", tree ?? [:])
                return tree
            }
        }
        
        // Fallback to stored pageElement
        if let pageElement = pageElement {
            let tree = hermesValueToDict(pageElement)
            NSLog("📦 Page tree from stored: %@", tree ?? [:])
            return tree
        }
        
        return nil
    }
    
    func triggerEvent(_ elementId: String, data: [String: Any] = [:]) {
        NSLog("🔥 Triggering event: %@", elementId)
        
        if let handler = eventHandlers[elementId] {
            handler()
        }
        
        var args = [
            HermesValue_createString(elementId),
            dictToHermesValue(data)
        ]
        
        if let result = HermesRuntime_callFunction(runtime, "runWorklet", &args, 2) {
            HermesValue_destroy(result)
        }
        
        for arg in args {
            HermesValue_destroy(arg)
        }
    }
    
    func setGlobalValue(_ name: String, value: Any) {
        var hermesValue: HermesValueRef?
        
        if let str = value as? String {
            hermesValue = HermesValue_createString(str)
        } else if let num = value as? Double {
            hermesValue = HermesValue_createNumber(num)
        } else if let num = value as? Int {
            hermesValue = HermesValue_createNumber(Double(num))
        } else if let bool = value as? Bool {
            hermesValue = HermesValue_createBool(bool)
        } else if let dict = value as? [String: Any] {
            hermesValue = dictToHermesValue(dict)
        }
        
        if let hermesValue = hermesValue {
            HermesRuntime_setGlobalProperty(runtime, name, hermesValue)
            HermesValue_destroy(hermesValue)
        }
    }
}

// MARK: - UI Rendering Extension

extension HermesRuntime {
    func renderTree(_ node: [String: Any], into parent: UIView, factory: ElementFactory) -> UIView? {
        guard let kind = node["kind"] as? String else { return nil }
        
        NSLog("🎨 Rendering: %@ with children count: %d", kind, (node["children"] as? [[String: Any]])?.count ?? 0)
        
        let view: UIView
        
        switch kind {
        case "page":
            view = parent
        case "text":
            let label = UILabel()
            if let data = node["data"] as? String {
                label.text = data
            }
            label.sizeToFit()
            view = label
        case "input":
            view = UITextField(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        case "image":
            view = UIImageView()
        case "view":
            view = UIView()
        case "comment":
            return nil
        default:
            view = UIView()
        }
        
        if let attrs = node["attributes"] as? [String: Any] {
            applyAttributes(attrs, to: view)
        }
        
        if let eventId = node["__eventId"] as? String {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            view.isUserInteractionEnabled = true
            view.addGestureRecognizer(tap)
            view.accessibilityIdentifier = eventId
        }
        
        if kind != "page" {
            parent.addSubview(view)
        }
        
        if let children = node["children"] as? [[String: Any]] {
            for child in children {
                _ = renderTree(child, into: view, factory: factory)
            }
        }
        
        return view
    }
    
    private func applyAttributes(_ attrs: [String: Any], to view: UIView) {
        if let className = attrs["class"] as? String {
            applyClass(className, to: view)
        }
        
        if let src = attrs["src"] as? String, let imageView = view as? UIImageView {
            loadImage(url: src, into: imageView)
        }
        
        if let text = attrs["text"] as? String, let label = view as? UILabel {
            label.text = text
        }
    }
    
    private func applyClass(_ className: String, to view: UIView) {
        switch className {
        case "main":
            view.backgroundColor = .white
            view.frame = UIScreen.main.bounds
        case "title":
            if let label = view as? UILabel {
                label.font = .boldSystemFont(ofSize: 24)
                label.textColor = .black
            }
            view.frame = CGRect(x: 20, y: 100, width: 300, height: 40)
        case "add":
            view.frame = CGRect(x: 20, y: 150, width: 350, height: 200)
        case "input":
            view.frame = CGRect(x: 0, y: 40, width: 350, height: 40)
            if let textField = view as? UITextField {
                textField.borderStyle = .roundedRect
                textField.placeholder = "Enter text..."
            }
        case "button":
            view.backgroundColor = .systemBlue
            view.layer.cornerRadius = 8
            view.frame = CGRect(x: 250, y: 0, width: 100, height: 40)
            view.isUserInteractionEnabled = true
            
            if view.subviews.isEmpty {
                let label = UILabel(frame: view.bounds)
                label.textAlignment = .center
                label.textColor = .white
                view.addSubview(label)
            }
        default:
            if view.frame == .zero {
                view.frame = CGRect(x: 0, y: 0, width: 100, height: 40)
            }
        }
    }
    
    private func loadImage(url: String, into imageView: UIImageView) {
        guard let imageUrl = URL(string: url) else { return }
        
        URLSession.shared.dataTask(with: imageUrl) { data, _, _ in
            guard let data = data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                imageView.image = image
                imageView.contentMode = .scaleAspectFit
                if imageView.frame.size == .zero {
                    imageView.frame.size = CGSize(width: 100, height: 100)
                }
            }
        }.resume()
    }
    
    @objc private func handleTap(_ sender: UITapGestureRecognizer) {
        guard let eventId = sender.view?.accessibilityIdentifier else { return }
        triggerEvent(eventId)
    }
}
