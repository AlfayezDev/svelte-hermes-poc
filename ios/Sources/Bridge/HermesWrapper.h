#ifndef HermesWrapper_h
#define HermesWrapper_h

#include <stddef.h>  // for size_t
#include <stdint.h>  // for uint8_t
#include <stdbool.h> // for bool

#ifdef __cplusplus
extern "C" {
#endif

// Opaque handle types
typedef struct HermesRuntime* HermesRuntimeRef;
typedef struct HermesValue* HermesValueRef;

// Value types
typedef enum {
    HermesValueUndefined = 0,
    HermesValueNull = 1,
    HermesValueBool = 2,
    HermesValueNumber = 3,
    HermesValueString = 4,
    HermesValueObject = 5,
    HermesValueArray = 6
} HermesValueType;

// Runtime management
HermesRuntimeRef HermesRuntime_create(void);
void HermesRuntime_destroy(HermesRuntimeRef runtime);
void HermesRuntime_executeFromData(HermesRuntimeRef runtime, const uint8_t* data, size_t length);

// Value management
HermesValueRef HermesValue_createUndefined(void);
HermesValueRef HermesValue_createNull(void);
HermesValueRef HermesValue_createBool(bool value);
HermesValueRef HermesValue_createNumber(double value);
HermesValueRef HermesValue_createString(const char* value);
HermesValueRef HermesValue_createObject(void);
HermesValueRef HermesValue_createArray(void);
void HermesValue_destroy(HermesValueRef value);

// Value inspection
HermesValueType HermesValue_getType(HermesValueRef value);
bool HermesValue_getBool(HermesValueRef value);
double HermesValue_getNumber(HermesValueRef value);
const char* HermesValue_getString(HermesValueRef value);

// Object operations
void HermesValue_setObjectProperty(HermesValueRef object, const char* key, HermesValueRef value);
HermesValueRef HermesValue_getObjectProperty(HermesValueRef object, const char* key);

// Array operations
void HermesValue_appendArrayElement(HermesValueRef array, HermesValueRef value);
HermesValueRef HermesValue_getArrayElement(HermesValueRef array, size_t index);
size_t HermesValue_getArrayLength(HermesValueRef array);

// Function calling
HermesValueRef HermesRuntime_callFunction(HermesRuntimeRef runtime, const char* functionName, HermesValueRef* args, size_t argCount);

// Global properties
void HermesRuntime_setGlobalProperty(HermesRuntimeRef runtime, const char* name, HermesValueRef value);
HermesValueRef HermesRuntime_getGlobalProperty(HermesRuntimeRef runtime, const char* name);

// Callbacks
typedef HermesValueRef (*HermesHostFunction)(HermesValueRef* args, size_t argCount, void* context);
void HermesRuntime_registerHostFunction(HermesRuntimeRef runtime, const char* name, HermesHostFunction callback, void* context);

#ifdef __cplusplus
}
#endif

#endif // HermesWrapper_h
