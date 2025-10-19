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
        auto val = obj.getProperty(rt, key.c_str());
        
        NSString *nsKey = @(key.c_str());
        if (val.isString()) {
            dict[nsKey] = @(val.asString(rt).utf8(rt).c_str());
        } else if (val.isNumber()) {
            dict[nsKey] = @(val.asNumber());
        } else if (val.isObject()) {
            auto childObj = val.asObject(rt);
            if (childObj.isArray(rt)) {
                auto arr = childObj.asArray(rt);
                NSMutableArray *nsArr = [NSMutableArray array];
                size_t len = arr.size(rt);
                for (size_t j = 0; j < len; j++) {
                    auto item = arr.getValueAtIndex(rt, j);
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
            auto obj = args[0].asObject(rt);
            return obj.getProperty(rt, "id");
        });
    rt.global().setProperty(rt, "__GetElementUniqueID", getID);
    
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

- (void)dealloc {
    if (_pageObject) delete _pageObject;
}

@end
