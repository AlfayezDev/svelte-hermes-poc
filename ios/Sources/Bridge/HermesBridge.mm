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
}

- (instancetype)init {
    if (self = [super init]) {
        _runtime = makeHermesRuntime();
        [self setupGlobals];
    }
    return self;
}

- (void)setupGlobals {
    auto &rt = *_runtime;
    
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
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return;
    
    auto buffer = std::make_shared<DataBuffer>(data);
    _runtime->evaluateJavaScript(buffer, "bundle.hbc");
}

@end
