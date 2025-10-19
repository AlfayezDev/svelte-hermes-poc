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
    std::shared_ptr<Runtime> _rt;
    std::unique_ptr<Object> _page;
    std::map<std::string, std::shared_ptr<Function>> _handlers;
}

- (instancetype)init {
    if (self = [super init]) {
        _rt = makeHermesRuntime();
        [self setupGlobals];
    }
    return self;
}

- (void)executeFromData:(NSData *)data {
    if (!data) {
        NSLog(@"❌ no data");
        return;
    }
    
    NSLog(@"✅ executing %lu bytes", (unsigned long)data.length);
    
    try {
        auto buffer = std::make_shared<DataBuffer>(data);
        _rt->evaluateJavaScript(buffer, "bundle.hbc");
        NSLog(@"✅ executed");
    } catch (const std::exception &e) {
        NSLog(@"❌ %s", e.what());
    }
}

- (void)setupGlobals {
    auto& rt = *_rt;
    HermesBridge* bridge = self;
    
    rt.global().setProperty(rt, "__CreatePage",
        Function::createFromHostFunction(rt, PropNameID::forAscii(rt, "__CreatePage"), 2,
            [bridge](Runtime& rt, const Value&, const Value* args, size_t) -> Value {
                bridge->_page = std::make_unique<Object>(rt);
                bridge->_page->setProperty(rt, "id", args[0]);
                bridge->_page->setProperty(rt, "index", args[1]);
                bridge->_page->setProperty(rt, "kind", String::createFromAscii(rt, "page"));
                bridge->_page->setProperty(rt, "children", Array(rt, 0));
                return Value(rt, *bridge->_page);
            }));
    
    rt.global().setProperty(rt, "__GetElementUniqueID",
        Function::createFromHostFunction(rt, PropNameID::forAscii(rt, "__GetElementUniqueID"), 1,
            [](Runtime& rt, const Value&, const Value* args, size_t) -> Value {
                return args[0].asObject(rt).getProperty(rt, "id");
            }));
    
    rt.global().setProperty(rt, "__AddEvent",
        Function::createFromHostFunction(rt, PropNameID::forAscii(rt, "__AddEvent"), 4,
            [bridge](Runtime& rt, const Value&, const Value* args, size_t count) -> Value {
                if (count < 4) return Value::undefined();
                
                Object element = args[0].asObject(rt);
                const Value& handlerArg = args[3];
                
                if (handlerArg.isObject()) {
                    Object obj = handlerArg.getObject(rt);
                    if (obj.isFunction(rt)) {
                        std::string id = [[NSUUID UUID].UUIDString UTF8String];
                        bridge->_handlers[id] = std::make_shared<Function>(obj.getFunction(rt));
                        element.setProperty(rt, "__eventId", String::createFromAscii(rt, id.c_str()));
                        NSLog(@"[Event] %s", id.c_str());
                    }
                }
                
                return Value::undefined();
            }));
    
    auto console = Object(rt);
    console.setProperty(rt, "log",
        Function::createFromHostFunction(rt, PropNameID::forAscii(rt, "log"), 0,
            [](Runtime& rt, const Value&, const Value* args, size_t count) {
                for (size_t i = 0; i < count; i++) {
                    printf("%s ", args[i].toString(rt).utf8(rt).c_str());
                }
                printf("\n");
                return Value::undefined();
            }));
    rt.global().setProperty(rt, "console", console);
}

- (void)execute {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"bundle" ofType:@"hbc"];
    if (!path) {
        NSLog(@"❌ bundle.hbc not found in bundle");
        return;
    }
    
    NSData *data = [NSData dataWithContentsOfFile:path];
    [self executeFromData:data];
}

- (NSDictionary *)jsiObjectToDict:(const Object&)obj {
    auto& rt = *_rt;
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
                        [nsArr addObject:[self jsiObjectToDict:item.asObject(rt)]];
                    }
                }
                dict[nsKey] = nsArr;
            } else {
                dict[nsKey] = [self jsiObjectToDict:childObj];
            }
        }
    }
    return dict;
}

- (NSDictionary *)getPageTree {
    if (!_page) return nil;
    return [self jsiObjectToDict:*_page];
}

- (void)triggerEvent:(NSString *)elementId withData:(NSDictionary *)data {
    std::string elemId = [elementId UTF8String];
    auto it = _handlers.find(elemId);
    if (it == _handlers.end()) return;
    
    try {
        it->second->call(*_rt);
        NSLog(@"✅ Event: %@", elementId);
    } catch (const std::exception &e) {
        NSLog(@"❌ Event error: %s", e.what());
    }
}

- (void)dealloc {
    _page.reset();
}

@end
