#import <Foundation/Foundation.h>

@interface HermesBridge : NSObject
- (void)execute;
- (void)executeFromData:(NSData *)data;
- (NSDictionary *)getPageTree;
- (void)triggerEvent:(NSString *)elementId withData:(NSDictionary *)data;
@end
