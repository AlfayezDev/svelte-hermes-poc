// ios/Sources/Bridge/HermesWrapper.cpp
#include "HermesWrapper.h"
#include <hermes/hermes.h>
#include <memory>
#include <string>
#include <vector>
#include <unordered_map>
#include <iostream>

using namespace facebook::hermes;
using namespace facebook::jsi;

// Custom buffer implementation for Hermes with unique name
class HermesDataBuffer : public Buffer {
    std::string str_;
public:
    HermesDataBuffer(std::string str) : str_(std::move(str)) {}
    size_t size() const override { return str_.size(); }
    const uint8_t* data() const override {
        return reinterpret_cast<const uint8_t*>(str_.data());
    }
};

// Internal C++ implementation
class HermesRuntimeImpl {
public:
    std::shared_ptr<Runtime> rt;
    std::unordered_map<std::string, HermesHostFunction> callbacks;
    std::unordered_map<std::string, void*> callbackContexts;
    
    HermesRuntimeImpl() : rt(makeHermesRuntime()) {
        setupConsole();
    }
    
    void setupConsole() {
        auto console = Object(*rt);
        console.setProperty(*rt, "log",
            Function::createFromHostFunction(*rt, PropNameID::forAscii(*rt, "log"), 0,
                [](Runtime& rt, const Value&, const Value* args, size_t count) {
                    for (size_t i = 0; i < count; i++) {
                        if (args[i].isString()) {
                            printf("%s ", args[i].asString(rt).utf8(rt).c_str());
                        } else if (args[i].isNumber()) {
                            printf("%f ", args[i].asNumber());
                        } else if (args[i].isBool()) {
                            printf("%s ", args[i].getBool() ? "true" : "false");
                        } else {
                            printf("[object] ");
                        }
                    }
                    printf("\n");
                    return Value::undefined();
                }));
        
        console.setProperty(*rt, "warn", console.getProperty(*rt, "log"));
        console.setProperty(*rt, "error", console.getProperty(*rt, "log"));
        rt->global().setProperty(*rt, "console", console);
    }
};

// Internal value wrapper
struct HermesValueImpl {
    HermesValueType type;
    bool boolValue;
    double numberValue;
    std::string stringValue;
    std::unordered_map<std::string, HermesValueImpl*> objectValue;
    std::vector<HermesValueImpl*> arrayValue;
    
    HermesValueImpl() : type(HermesValueUndefined), boolValue(false), numberValue(0.0) {}
    
    ~HermesValueImpl() {
        // Clean up nested values
        for (auto& pair : objectValue) {
            delete pair.second;
        }
        for (auto* val : arrayValue) {
            delete val;
        }
    }
    
    // Copy constructor
    HermesValueImpl(const HermesValueImpl& other)
        : type(other.type), boolValue(other.boolValue),
          numberValue(other.numberValue), stringValue(other.stringValue) {
        // Deep copy objects
        for (const auto& [key, val] : other.objectValue) {
            objectValue[key] = new HermesValueImpl(*val);
        }
        // Deep copy arrays
        for (auto* val : other.arrayValue) {
            arrayValue.push_back(new HermesValueImpl(*val));
        }
    }
};

// Helper function to convert JSI Value to HermesValueImpl
static HermesValueImpl* jsiToHermesValue(Runtime& rt, const Value& val) {
    auto* result = new HermesValueImpl();
    
    if (val.isUndefined()) {
        result->type = HermesValueUndefined;
    } else if (val.isNull()) {
        result->type = HermesValueNull;
    } else if (val.isBool()) {
        result->type = HermesValueBool;
        result->boolValue = val.getBool();
    } else if (val.isNumber()) {
        result->type = HermesValueNumber;
        result->numberValue = val.asNumber();
    } else if (val.isString()) {
        result->type = HermesValueString;
        result->stringValue = val.asString(rt).utf8(rt);
    } else if (val.isObject()) {
        Object obj = val.asObject(rt);
        if (obj.isArray(rt)) {
            result->type = HermesValueArray;
            Array arr = obj.asArray(rt);
            size_t length = arr.size(rt);
            for (size_t i = 0; i < length; i++) {
                result->arrayValue.push_back(jsiToHermesValue(rt, arr.getValueAtIndex(rt, i)));
            }
        } else {
            result->type = HermesValueObject;
            auto propNames = obj.getPropertyNames(rt);
            size_t count = propNames.size(rt);
            for (size_t i = 0; i < count; i++) {
                std::string key = propNames.getValueAtIndex(rt, i).asString(rt).utf8(rt);
                result->objectValue[key] = jsiToHermesValue(rt, obj.getProperty(rt, key.c_str()));
            }
        }
    }
    
    return result;
}

// Helper function to convert HermesValueImpl to JSI Value
static Value hermesValueToJsi(Runtime& rt, HermesValueImpl* val) {
    if (!val) return Value::undefined();
    
    switch (val->type) {
        case HermesValueUndefined: return Value::undefined();
        case HermesValueNull: return Value::null();
        case HermesValueBool: return Value(val->boolValue);
        case HermesValueNumber: return Value(val->numberValue);
        case HermesValueString: return String::createFromUtf8(rt, val->stringValue);
        case HermesValueObject: {
            Object obj(rt);
            for (const auto& [key, value] : val->objectValue) {
                obj.setProperty(rt, key.c_str(), hermesValueToJsi(rt, value));
            }
            return std::move(obj);
        }
        case HermesValueArray: {
            Array arr(rt, val->arrayValue.size());
            for (size_t i = 0; i < val->arrayValue.size(); i++) {
                arr.setValueAtIndex(rt, i, hermesValueToJsi(rt, val->arrayValue[i]));
            }
            return std::move(arr);
        }
    }
    return Value::undefined();
}

// C API Implementation

extern "C" {

HermesRuntimeRef HermesRuntime_create(void) {
    return reinterpret_cast<HermesRuntimeRef>(new HermesRuntimeImpl());
}

void HermesRuntime_destroy(HermesRuntimeRef runtime) {
    delete reinterpret_cast<HermesRuntimeImpl*>(runtime);
}

void HermesRuntime_executeFromData(HermesRuntimeRef runtime, const uint8_t* data, size_t length) {
    if (!runtime || !data) return;
    
    auto* impl = reinterpret_cast<HermesRuntimeImpl*>(runtime);
    
    try {
        // Create a buffer from the data
        std::string code(reinterpret_cast<const char*>(data), length);
        auto buffer = std::make_shared<HermesDataBuffer>(std::move(code));
        impl->rt->evaluateJavaScript(buffer, "bundle.hbc");
        printf("✅ Executed %zu bytes\n", length);
    } catch (const JSIException& e) {
        std::cerr << "JS Error: " << e.what() << std::endl;
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << std::endl;
    }
}

HermesValueRef HermesValue_createUndefined(void) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueUndefined;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createNull(void) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueNull;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createBool(bool value) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueBool;
    val->boolValue = value;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createNumber(double value) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueNumber;
    val->numberValue = value;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createString(const char* value) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueString;
    if (value) val->stringValue = value;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createObject(void) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueObject;
    return reinterpret_cast<HermesValueRef>(val);
}

HermesValueRef HermesValue_createArray(void) {
    auto* val = new HermesValueImpl();
    val->type = HermesValueArray;
    return reinterpret_cast<HermesValueRef>(val);
}

void HermesValue_destroy(HermesValueRef value) {
    delete reinterpret_cast<HermesValueImpl*>(value);
}

HermesValueType HermesValue_getType(HermesValueRef value) {
    if (!value) return HermesValueUndefined;
    return reinterpret_cast<HermesValueImpl*>(value)->type;
}

bool HermesValue_getBool(HermesValueRef value) {
    if (!value) return false;
    return reinterpret_cast<HermesValueImpl*>(value)->boolValue;
}

double HermesValue_getNumber(HermesValueRef value) {
    if (!value) return 0.0;
    return reinterpret_cast<HermesValueImpl*>(value)->numberValue;
}

const char* HermesValue_getString(HermesValueRef value) {
    if (!value) return nullptr;
    auto* impl = reinterpret_cast<HermesValueImpl*>(value);
    return impl->stringValue.c_str();
}

void HermesValue_setObjectProperty(HermesValueRef object, const char* key, HermesValueRef value) {
    if (!object || !key || !value) return;
    auto* objImpl = reinterpret_cast<HermesValueImpl*>(object);
    auto* valImpl = reinterpret_cast<HermesValueImpl*>(value);
    
    // Create a copy of the value
    auto* copy = new HermesValueImpl(*valImpl);
    objImpl->objectValue[key] = copy;
}

HermesValueRef HermesValue_getObjectProperty(HermesValueRef object, const char* key) {
    if (!object || !key) return nullptr;
    auto* impl = reinterpret_cast<HermesValueImpl*>(object);
    
    auto it = impl->objectValue.find(key);
    if (it != impl->objectValue.end()) {
        // Return a copy
        return reinterpret_cast<HermesValueRef>(new HermesValueImpl(*it->second));
    }
    return HermesValue_createUndefined();
}

void HermesValue_appendArrayElement(HermesValueRef array, HermesValueRef value) {
    if (!array || !value) return;
    auto* arrImpl = reinterpret_cast<HermesValueImpl*>(array);
    auto* valImpl = reinterpret_cast<HermesValueImpl*>(value);
    
    // Create a copy of the value
    arrImpl->arrayValue.push_back(new HermesValueImpl(*valImpl));
}

HermesValueRef HermesValue_getArrayElement(HermesValueRef array, size_t index) {
    if (!array) return nullptr;
    auto* impl = reinterpret_cast<HermesValueImpl*>(array);
    
    if (index < impl->arrayValue.size()) {
        // Return a copy
        return reinterpret_cast<HermesValueRef>(new HermesValueImpl(*impl->arrayValue[index]));
    }
    return HermesValue_createUndefined();
}

size_t HermesValue_getArrayLength(HermesValueRef array) {
    if (!array) return 0;
    auto* impl = reinterpret_cast<HermesValueImpl*>(array);
    return impl->arrayValue.size();
}

HermesValueRef HermesRuntime_callFunction(HermesRuntimeRef runtime, const char* functionName, HermesValueRef* args, size_t argCount) {
    if (!runtime || !functionName) return HermesValue_createUndefined();
    
    auto* impl = reinterpret_cast<HermesRuntimeImpl*>(runtime);
    
    try {
        Value funcValue = impl->rt->global().getProperty(*impl->rt, functionName);
        if (!funcValue.isObject() || !funcValue.asObject(*impl->rt).isFunction(*impl->rt)) {
            return HermesValue_createUndefined();
        }
        
        Function func = funcValue.asObject(*impl->rt).asFunction(*impl->rt);
        
        if (argCount == 0) {
            Value result = func.call(*impl->rt);
            return reinterpret_cast<HermesValueRef>(jsiToHermesValue(*impl->rt, result));
        }
        
        std::vector<Value> jsiArgs;
        jsiArgs.reserve(argCount);
        for (size_t i = 0; i < argCount; i++) {
            if (args && args[i]) {
                jsiArgs.push_back(hermesValueToJsi(*impl->rt, reinterpret_cast<HermesValueImpl*>(args[i])));
            } else {
                jsiArgs.push_back(Value::undefined());
            }
        }
        
        const Value* argsPtr = jsiArgs.data();
        Value result = func.call(*impl->rt, argsPtr, argCount);
        return reinterpret_cast<HermesValueRef>(jsiToHermesValue(*impl->rt, result));
    } catch (const std::exception& e) {
        std::cerr << "Error calling function: " << e.what() << std::endl;
        return HermesValue_createUndefined();
    }
}

void HermesRuntime_setGlobalProperty(HermesRuntimeRef runtime, const char* name, HermesValueRef value) {
    if (!runtime || !name || !value) return;
    
    auto* impl = reinterpret_cast<HermesRuntimeImpl*>(runtime);
    auto* valImpl = reinterpret_cast<HermesValueImpl*>(value);
    
    try {
        Value jsiValue = hermesValueToJsi(*impl->rt, valImpl);
        impl->rt->global().setProperty(*impl->rt, name, std::move(jsiValue));
    } catch (const std::exception& e) {
        std::cerr << "Error setting global property: " << e.what() << std::endl;
    }
}

HermesValueRef HermesRuntime_getGlobalProperty(HermesRuntimeRef runtime, const char* name) {
    if (!runtime || !name) return HermesValue_createUndefined();
    
    auto* impl = reinterpret_cast<HermesRuntimeImpl*>(runtime);
    
    try {
        Value val = impl->rt->global().getProperty(*impl->rt, name);
        return reinterpret_cast<HermesValueRef>(jsiToHermesValue(*impl->rt, val));
    } catch (const std::exception& e) {
        std::cerr << "Error getting global property: " << e.what() << std::endl;
        return HermesValue_createUndefined();
    }
}

void HermesRuntime_registerHostFunction(HermesRuntimeRef runtime, const char* name, HermesHostFunction callback, void* context) {
    if (!runtime || !name || !callback) return;
    
    auto* impl = reinterpret_cast<HermesRuntimeImpl*>(runtime);
    
    // Store the callback and context
    std::string funcName(name);
    impl->callbacks[funcName] = callback;
    impl->callbackContexts[funcName] = context;
    
    impl->rt->global().setProperty(*impl->rt, name,
        Function::createFromHostFunction(*impl->rt, PropNameID::forAscii(*impl->rt, name), 0,
            [impl, funcName](Runtime& rt, const Value&, const Value* args, size_t count) -> Value {
                auto callbackIt = impl->callbacks.find(funcName);
                auto contextIt = impl->callbackContexts.find(funcName);
                
                if (callbackIt == impl->callbacks.end()) {
                    return Value::undefined();
                }
                
                auto callback = callbackIt->second;
                auto context = contextIt != impl->callbackContexts.end() ? contextIt->second : nullptr;
                
                std::vector<HermesValueRef> hermesArgs;
                hermesArgs.reserve(count);
                for (size_t i = 0; i < count; i++) {
                    hermesArgs.push_back(reinterpret_cast<HermesValueRef>(jsiToHermesValue(rt, args[i])));
                }
                
                HermesValueRef result = callback(hermesArgs.data(), count, context);
                Value jsiResult = hermesValueToJsi(rt, reinterpret_cast<HermesValueImpl*>(result));
                
                // Clean up arguments
                for (auto arg : hermesArgs) {
                    HermesValue_destroy(arg);
                }
                HermesValue_destroy(result);
                
                return jsiResult;
            }));
}

} // extern "C"
