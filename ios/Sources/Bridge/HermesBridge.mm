#import "HermesBridge.h"
#include <hermes/hermes.h>

using namespace facebook::hermes;
using namespace facebook::jsi;

class DataBuffer : public Buffer {
    NSData *data_;
public:
    DataBuffer(NSData *data) : data_(data) {}
    size_t size() const override { return data_.length; }
    const uint8_t* data() const override { return (const uint8_t*)data_.bytes; }
};

@implementation HermesBridge {
    std::shared_ptr<Runtime> _runtime;
    Object *_pageObject;
    std::map<std::string, std::shared_ptr<Function>> _eventHandlers;
}

- (instancetype)init {
    if (self = [super init]) {
        _runtime = makeHermesRuntime();
        _pageObject = nullptr;
        [self setupGlobals];
    }
    return self;
}

- (NSDictionary *)jsiObjectToDict:(const Object &)obj runtime:(Runtime &)rt {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    auto propNames = obj.getPropertyNames(rt);
    size_t count = propNames.size(rt);
    
    for (size_t i = 0; i < count; i++) {
        auto key = propNames.getValueAtIndex(rt, i).asString(rt).utf8(rt);
        Value val = obj.getProperty(rt, key.c_str());
        
        NSString *nsKey = @(key.c_str());
        if (val.isString()) {
            dict[nsKey] = @(val.asString(rt).utf8(rt).c_str());
        } else if (val.isNumber()) {
            dict[nsKey] = @(val.asNumber());
        } else if (val.isObject()) {
            Object childObj = val.asObject(rt);
            if (childObj.isArray(rt)) {
                Array arr = childObj.asArray(rt);
                NSMutableArray *nsArr = [NSMutableArray array];
                size_t len = arr.size(rt);
                for (size_t j = 0; j < len; j++) {
                    Value item = arr.getValueAtIndex(rt, j);
                    if (item.isObject()) {
                        [nsArr addObject:[self jsiObjectToDict:item.asObject(rt) runtime:rt]];
                    }
                }
                dict[nsKey] = nsArr;
            } else {
                dict[nsKey] = [self jsiObjectToDict:childObj runtime:rt];
            }
        }
    }
    return dict;
}

- (void)setupGlobals {
    auto &rt = *_runtime;
    HermesBridge *bridge = self;
    
    auto createPage = Function::createFromHostFunction(rt,
        PropNameID::forAscii(rt, "__CreatePage"), 2,
        [bridge](Runtime &rt, const Value &, const Value *args, size_t) -> Value {
            auto obj = new Object(rt);
            obj->setProperty(rt, "id", args[0]);
            obj->setProperty(rt, "index", args[1]);
            obj->setProperty(rt, "kind", String::createFromAscii(rt, "page"));
            obj->setProperty(rt, "children", Array(rt, 0));
            bridge->_pageObject = obj;
            return Value(rt, *obj);
        });
    rt.global().setProperty(rt, "__CreatePage", createPage);
    
    auto getID = Function::createFromHostFunction(rt,
        PropNameID::forAscii(rt, "__GetElementUniqueID"), 1,
        [](Runtime &rt, const Value &, const Value *args, size_t) -> Value {
            Object obj = args[0].asObject(rt);
            return obj.getProperty(rt, "id");
        });
    rt.global().setProperty(rt, "__GetElementUniqueID", getID);
    
    auto addEvent = Function::createFromHostFunction(rt,
        PropNameID::forAscii(rt, "__AddEvent"), 4,
        [bridge](Runtime &rt, const Value &, const Value *args, size_t count) -> Value {
            if (count < 4) return Value::undefined();
            
            Object element = args[0].asObject(rt);
            const Value &handlerArg = args[3];
        NSLog(@"[__AddEvent] handlerArg isObject: %d, isFunction: %d",
              handlerArg.isObject(),
              handlerArg.isObject() && handlerArg.getObject(rt).isFunction(rt));
       
            // Extract function directly
            if (handlerArg.isObject()) {
                Object obj = handlerArg.getObject(rt);
                if (obj.isFunction(rt)) {
                    std::string elemId = [[NSUUID UUID].UUIDString UTF8String];
                    bridge->_eventHandlers[elemId] = std::make_shared<Function>(obj.getFunction(rt));
                    
                    // Store ID on element attributes
                    element.setProperty(rt, "__eventId",
                        String::createFromAscii(rt, elemId.c_str()));
                    
                    NSLog(@"[Event Registered] %s", elemId.c_str());
                    return Value::undefined();
                }
            }
            
            return Value::undefined();
        });
    rt.global().setProperty(rt, "__AddEvent", addEvent);
    
    auto log = Function::createFromHostFunction(rt, PropNameID::forAscii(rt, "log"), 0,
        [](Runtime &rt, const Value &, const Value *args, size_t count) {
            for (size_t i = 0; i < count; i++) {
                printf("%s ", args[i].toString(rt).utf8(rt).c_str());
            }
            printf("\n");
            return Value::undefined();
        });
    auto console = Object(rt);
    console.setProperty(rt, "log", log);
    rt.global().setProperty(rt, "console", console);
}

- (void)execute {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"bundle" ofType:@"hbc"];
    if (!path) {
        NSLog(@"❌ bundle.hbc not found");
        return;
    }
    
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) {
        NSLog(@"❌ failed to read bundle.hbc");
        return;
    }
    
    NSLog(@"✅ executing bundle.hbc (%lu bytes)", (unsigned long)data.length);
    
    try {
        auto buffer = std::make_shared<DataBuffer>(data);
        _runtime->evaluateJavaScript(buffer, "bundle.hbc");
        NSLog(@"✅ bundle executed");
    } catch (const std::exception &e) {
        NSLog(@"❌ execution error: %s", e.what());
    }
}

- (NSDictionary *)getPageTree {
    if (!_pageObject) return nil;
    return [self jsiObjectToDict:*_pageObject runtime:*_runtime];
}

- (void)triggerEvent:(NSString *)elementId withData:(NSDictionary *)data {
    std::string elemId = [elementId UTF8String];
    auto it = _eventHandlers.find(elemId);
    if (it == _eventHandlers.end()) return;
    
    auto &rt = *_runtime;
    try {
        it->second->call(rt);
        NSLog(@"✅ Event: %@", elementId);
    } catch (const std::exception &e) {
        NSLog(@"❌ Event error: %s", e.what());
    }
}

- (void)dealloc {
    if (_pageObject) delete _pageObject;
}

@end
