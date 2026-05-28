#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * MSCStubLibraryVersion(void);
FOUNDATION_EXPORT NSError * MSCStubNotImplementedError(NSString *operation);

typedef void (^MSCMediasoupConnectCallback)(void);
typedef void (^MSCMediasoupErrorCallback)(NSError *error);
typedef void (^MSCMediasoupProduceCallback)(NSString * _Nullable producerId);
typedef void (^MSCMediasoupProduceDataCallback)(NSString * _Nullable dataProducerId);
typedef void (^MSCMediasoupConnectionStateHandler)(NSString *state);
typedef void (^MSCMediasoupConnectHandler)(NSString *dtlsParametersJson, MSCMediasoupConnectCallback callback, MSCMediasoupErrorCallback errback);
typedef void (^MSCMediasoupProduceHandler)(NSString *kind, NSString *rtpParametersJson, NSString * _Nullable appDataJson, MSCMediasoupProduceCallback callback, MSCMediasoupErrorCallback errback);
typedef void (^MSCMediasoupProduceDataHandler)(NSString *sctpStreamParametersJson, NSString *label, NSString *protocol, NSString * _Nullable appDataJson, MSCMediasoupProduceDataCallback callback, MSCMediasoupErrorCallback errback);
typedef void (^MSCMediasoupProducerTransportCloseHandler)(void);
typedef void (^MSCMediasoupConsumerTransportCloseHandler)(void);
typedef void (^MSCMediasoupDataProducerOpenHandler)(void);
typedef void (^MSCMediasoupDataProducerCloseHandler)(void);
typedef void (^MSCMediasoupDataProducerBufferedAmountChangeHandler)(uint64_t sentDataSize);
typedef void (^MSCMediasoupDataProducerTransportCloseHandler)(void);
typedef void (^MSCMediasoupDataConsumerStateHandler)(NSString *state);
typedef void (^MSCMediasoupDataConsumerConnectingHandler)(void);
typedef void (^MSCMediasoupDataConsumerOpenHandler)(void);
typedef void (^MSCMediasoupDataConsumerClosingHandler)(void);
typedef void (^MSCMediasoupDataConsumerCloseHandler)(void);
typedef void (^MSCMediasoupDataConsumerTransportCloseHandler)(void);
typedef void (^MSCMediasoupDataConsumerMessageHandler)(NSData *data, BOOL binary);

@interface MSCMediasoupTransportConfiguration : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *iceParametersJson;
@property (nonatomic, copy, readonly) NSString *iceCandidatesJson;
@property (nonatomic, copy, readonly) NSString *dtlsParametersJson;
@property (nonatomic, copy, nullable, readonly) NSString *sctpParametersJson;
@property (nonatomic, copy, nullable, readonly) NSString *appDataJson;

- (instancetype)initWithIdentifier:(NSString *)identifier
								 iceParametersJson:(NSString *)iceParametersJson
								 iceCandidatesJson:(NSString *)iceCandidatesJson
								dtlsParametersJson:(NSString *)dtlsParametersJson
								sctpParametersJson:(nullable NSString *)sctpParametersJson
											 appDataJson:(nullable NSString *)appDataJson NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

@interface MSCMediasoupProduceOptions : NSObject

@property (nonatomic, copy, nullable, readonly) NSString *encodingsJson;
@property (nonatomic, copy, nullable, readonly) NSString *codecOptionsJson;
@property (nonatomic, copy, nullable, readonly) NSString *codecJson;
@property (nonatomic, copy, nullable, readonly) NSString *appDataJson;

- (instancetype)initWithEncodingsJson:(nullable NSString *)encodingsJson
									 codecOptionsJson:(nullable NSString *)codecOptionsJson
											 codecJson:(nullable NSString *)codecJson
													appDataJson:(nullable NSString *)appDataJson NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

@interface MSCMediasoupConsumeOptions : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *producerId;
@property (nonatomic, copy, readonly) NSString *kind;
@property (nonatomic, copy, readonly) NSString *rtpParametersJson;
@property (nonatomic, copy, nullable, readonly) NSString *appDataJson;

- (instancetype)initWithIdentifier:(NSString *)identifier
												producerId:(NSString *)producerId
															kind:(NSString *)kind
						 rtpParametersJson:(NSString *)rtpParametersJson
								appDataJson:(nullable NSString *)appDataJson NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

@interface MSCMediasoupProduceDataOptions : NSObject

@property (nonatomic, copy, readonly) NSString *label;
@property (nonatomic, copy, readonly) NSString *protocol;
@property (nonatomic, assign, readonly) BOOL ordered;
@property (nonatomic, strong, nullable, readonly) NSNumber *maxRetransmits;
@property (nonatomic, strong, nullable, readonly) NSNumber *maxPacketLifeTime;
@property (nonatomic, copy, nullable, readonly) NSString *appDataJson;

- (instancetype)initWithLabel:(NSString *)label
									protocol:(NSString *)protocol
									 ordered:(BOOL)ordered
									maxRetransmits:(nullable NSNumber *)maxRetransmits
								 maxPacketLifeTime:(nullable NSNumber *)maxPacketLifeTime
									 appDataJson:(nullable NSString *)appDataJson NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

@interface MSCMediasoupConsumeDataOptions : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *dataProducerId;
@property (nonatomic, assign, readonly) uint16_t streamId;
@property (nonatomic, copy, readonly) NSString *label;
@property (nonatomic, copy, readonly) NSString *protocol;
@property (nonatomic, copy, nullable, readonly) NSString *appDataJson;

- (instancetype)initWithIdentifier:(NSString *)identifier
								dataProducerId:(NSString *)dataProducerId
									 streamId:(uint16_t)streamId
										 label:(NSString *)label
									 protocol:(NSString *)protocol
									 appDataJson:(nullable NSString *)appDataJson NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

@class MSCMediasoupProducerHandle;
@class MSCMediasoupConsumerHandle;
@class MSCMediasoupDataProducerHandle;
@class MSCMediasoupDataConsumerHandle;
@class MSCSendTransportHandle;
@class MSCRecvTransportHandle;
@class RTCPeerConnectionFactory;

@interface MSCMediasoupDeviceHandle : NSObject

@property (nonatomic, assign, readonly, getter=isLoaded) BOOL loaded;
@property (nonatomic, copy, nullable, readonly) NSString *routerRtpCapabilitiesJson;
@property (nonatomic, copy, readonly) NSString *libraryVersion;

- (BOOL)loadWithRouterRtpCapabilitiesJson:(NSString *)routerRtpCapabilitiesJson error:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)rtpCapabilitiesJsonWithError:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)sctpCapabilitiesJsonWithError:(NSError * _Nullable * _Nullable)error;
- (BOOL)canProduceKind:(NSString *)kind error:(NSError * _Nullable * _Nullable)error;
- (BOOL)validateCanProduceKind:(NSString *)kind error:(NSError * _Nullable * _Nullable)error;
- (BOOL)canProduceValueForKind:(NSString *)kind;
- (nullable RTCPeerConnectionFactory *)peerConnectionFactory;
- (nullable MSCSendTransportHandle *)createSendTransportWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
																																		 error:(NSError * _Nullable * _Nullable)error;
- (nullable MSCRecvTransportHandle *)createRecvTransportWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
																																		 error:(NSError * _Nullable * _Nullable)error;

@end

@interface MSCMediasoupTransportHandle : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *connectionState;

- (BOOL)isClosed;
- (void)close;
- (nullable NSString *)statsJsonWithError:(NSError * _Nullable * _Nullable)error;
- (BOOL)restartIceWithIceParametersJson:(NSString *)iceParametersJson error:(NSError * _Nullable * _Nullable)error;
- (BOOL)updateIceServersWithIceServersJson:(NSString *)iceServersJson error:(NSError * _Nullable * _Nullable)error;
- (void)setConnectionStateHandler:(nullable MSCMediasoupConnectionStateHandler)handler;
- (void)simulateStateChange:(NSString *)state;

@end

@interface MSCSendTransportHandle : MSCMediasoupTransportHandle

- (void)setConnectHandler:(nullable MSCMediasoupConnectHandler)handler;
- (void)setProduceHandler:(nullable MSCMediasoupProduceHandler)handler;
- (void)setProduceDataHandler:(nullable MSCMediasoupProduceDataHandler)handler;
- (nullable MSCMediasoupProducerHandle *)produceWithTrack:(nullable id)track
																									options:(MSCMediasoupProduceOptions *)options
																										error:(NSError * _Nullable * _Nullable)error;
- (nullable MSCMediasoupDataProducerHandle *)produceDataWithOptions:(MSCMediasoupProduceDataOptions *)options
																	 error:(NSError * _Nullable * _Nullable)error;

@end

@interface MSCRecvTransportHandle : MSCMediasoupTransportHandle

- (void)setConnectHandler:(nullable MSCMediasoupConnectHandler)handler;
- (nullable MSCMediasoupConsumerHandle *)consumeWithOptions:(MSCMediasoupConsumeOptions *)options
																											 error:(NSError * _Nullable * _Nullable)error;
- (nullable MSCMediasoupDataConsumerHandle *)consumeDataWithOptions:(MSCMediasoupConsumeDataOptions *)options
																		error:(NSError * _Nullable * _Nullable)error;

@end

@interface MSCMediasoupProducerHandle : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *localId;
@property (nonatomic, copy, readonly) NSString *kind;
@property (nonatomic, assign, readonly, getter=isPaused) BOOL paused;
@property (nonatomic, assign, readonly, getter=isClosed) BOOL closed;
@property (nonatomic, copy, readonly) NSString *appDataJson;
@property (nonatomic, copy, readonly) NSString *rtpParametersJson;
@property (nonatomic, assign, readonly) NSUInteger maxSpatialLayer;
@property (nonatomic, strong, nullable, readonly) id track;

- (void)close;
- (void)pause;
- (void)resume;
- (nullable NSString *)statsJsonWithError:(NSError * _Nullable * _Nullable)error;
- (BOOL)replaceTrack:(nullable id)track error:(NSError * _Nullable * _Nullable)error;
- (BOOL)setMaxSpatialLayer:(NSUInteger)maxSpatialLayer error:(NSError * _Nullable * _Nullable)error;
- (void)setTransportCloseHandler:(nullable MSCMediasoupProducerTransportCloseHandler)handler;

@end

@interface MSCMediasoupConsumerHandle : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *localId;
@property (nonatomic, copy, readonly) NSString *producerId;
@property (nonatomic, copy, readonly) NSString *kind;
@property (nonatomic, assign, readonly, getter=isPaused) BOOL paused;
@property (nonatomic, assign, readonly, getter=isClosed) BOOL closed;
@property (nonatomic, copy, readonly) NSString *appDataJson;
@property (nonatomic, copy, readonly) NSString *rtpParametersJson;
@property (nonatomic, strong, nullable, readonly) id track;

- (void)close;
- (void)pause;
- (void)resume;
- (nullable NSString *)statsJsonWithError:(NSError * _Nullable * _Nullable)error;
- (void)setTransportCloseHandler:(nullable MSCMediasoupConsumerTransportCloseHandler)handler;

@end

@interface MSCMediasoupDataProducerHandle : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *localId;
@property (nonatomic, copy, readonly) NSString *sctpStreamParametersJson;
@property (nonatomic, copy, readonly) NSString *readyState;
@property (nonatomic, copy, readonly) NSString *label;
@property (nonatomic, copy, readonly) NSString *protocolName;
@property (nonatomic, assign, readonly) uint64_t bufferedAmount;
@property (nonatomic, copy, readonly) NSString *appDataJson;
@property (nonatomic, assign, readonly, getter=isClosed) BOOL closed;

- (void)close;
- (void)sendData:(NSData *)data binary:(BOOL)binary;
- (void)setOpenHandler:(nullable MSCMediasoupDataProducerOpenHandler)handler;
- (void)setCloseHandler:(nullable MSCMediasoupDataProducerCloseHandler)handler;
- (void)setBufferedAmountChangeHandler:(nullable MSCMediasoupDataProducerBufferedAmountChangeHandler)handler;
- (void)setTransportCloseHandler:(nullable MSCMediasoupDataProducerTransportCloseHandler)handler;

@end

@interface MSCMediasoupDataConsumerHandle : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *localId;
@property (nonatomic, copy, readonly) NSString *dataProducerId;
@property (nonatomic, copy, readonly) NSString *sctpStreamParametersJson;
@property (nonatomic, copy, readonly) NSString *readyState;
@property (nonatomic, copy, readonly) NSString *label;
@property (nonatomic, copy, readonly) NSString *protocolName;
@property (nonatomic, copy, readonly) NSString *appDataJson;
@property (nonatomic, assign, readonly, getter=isClosed) BOOL closed;

- (void)close;
- (void)setStateHandler:(nullable MSCMediasoupDataConsumerStateHandler)handler;
- (void)setConnectingHandler:(nullable MSCMediasoupDataConsumerConnectingHandler)handler;
- (void)setOpenHandler:(nullable MSCMediasoupDataConsumerOpenHandler)handler;
- (void)setClosingHandler:(nullable MSCMediasoupDataConsumerClosingHandler)handler;
- (void)setCloseHandler:(nullable MSCMediasoupDataConsumerCloseHandler)handler;
- (void)setTransportCloseHandler:(nullable MSCMediasoupDataConsumerTransportCloseHandler)handler;
- (void)setMessageHandler:(nullable MSCMediasoupDataConsumerMessageHandler)handler;

@end

NS_ASSUME_NONNULL_END
