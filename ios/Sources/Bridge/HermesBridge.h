#import <Foundation/Foundation.h>

@interface HermesBridge : NSObject
- (instancetype)init;
- (void)execute;
- (NSDictionary *)getPageTree;
- (void)triggerEvent:(NSString *)elementId withData:(NSDictionary *)data;
@end
