#import "mediasoupclient_wrapper.h"
#import <TargetConditionals.h>

static NSString * const MSCMediasoupErrorDomain = @"com.mediasfu.mediasoupclient";

#if defined(MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING) && \
    TARGET_OS_IPHONE
#define MSC_USE_REAL_BINDING 1
#else
#define MSC_USE_REAL_BINDING 0
#endif

#if MSC_USE_REAL_BINDING
#if __has_include(<WebRTC/RTCPeerConnectionFactory.h>)
#import <WebRTC/RTCDefaultVideoDecoderFactory.h>
#import <WebRTC/RTCDefaultVideoEncoderFactory.h>
#import <WebRTC/RTCVideoDecoderH264.h>
#import <WebRTC/RTCVideoDecoderVP9.h>
#import <WebRTC/RTCVideoEncoderH264.h>
#import <WebRTC/RTCVideoEncoderVP9.h>
#import <WebRTC/RTCPeerConnectionFactory.h>
#import <WebRTC/RTCMediaStreamTrack.h>
#else
#import "sdk/objc/components/video_codec/RTCDefaultVideoDecoderFactory.h"
#import "sdk/objc/components/video_codec/RTCDefaultVideoEncoderFactory.h"
#import "sdk/objc/api/video_codec/RTCVideoDecoderH264.h"
#import "sdk/objc/api/video_codec/RTCVideoDecoderVP9.h"
#import "sdk/objc/api/video_codec/RTCVideoEncoderH264.h"
#import "sdk/objc/api/video_codec/RTCVideoEncoderVP9.h"
#import "sdk/objc/api/peerconnection/RTCPeerConnectionFactory.h"
#import "sdk/objc/api/peerconnection/RTCMediaStreamTrack.h"
#endif
#import "private/RTCMediaStreamTrack+Private.h"
#import "private/RTCPeerConnectionFactory+Private.h"

#include "mediasoupclient.hpp"
#include "ortc.hpp"
#include <json.hpp>
#include <rtc_base/copy_on_write_buffer.h>

#include <algorithm>
#include <cctype>
#include <future>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

using json = nlohmann::json;
#endif

#if MSC_USE_REAL_BINDING
static BOOL MSCCodecInfosContainCodec(NSArray<RTCVideoCodecInfo *> *codecs,
                                      RTCVideoCodecInfo *candidate)
{
    for (RTCVideoCodecInfo *codec in codecs) {
        if ([codec isEqualToCodecInfo:candidate]) {
            return YES;
        }
    }
    return NO;
}

static NSArray<RTCVideoCodecInfo *> *MSCMergeCodecInfos(
    NSArray<RTCVideoCodecInfo *> *primary,
    NSArray<RTCVideoCodecInfo *> *secondary)
{
    NSMutableArray<RTCVideoCodecInfo *> *merged =
        primary != nil ? [primary mutableCopy] : [NSMutableArray array];

    for (RTCVideoCodecInfo *codec in secondary ?: @[]) {
        if (!MSCCodecInfosContainCodec(merged, codec)) {
            [merged addObject:codec];
        }
    }

    return [merged copy];
}

static NSArray<RTCVideoCodecInfo *> *MSCDefaultVideoEncoderFactorySupportedCodecs(
    RTCDefaultVideoEncoderFactory *factory)
{
    id factoryObject = factory;
    if (factoryObject != nil && [factoryObject respondsToSelector:@selector(supportedCodecs)]) {
        return [factoryObject supportedCodecs];
    }
    if ([RTCDefaultVideoEncoderFactory respondsToSelector:@selector(supportedCodecs)]) {
        return [RTCDefaultVideoEncoderFactory supportedCodecs];
    }
    return @[];
}

@interface MSCVP9InclusiveVideoEncoderFactory : NSObject <RTCVideoEncoderFactory>
@end

@implementation MSCVP9InclusiveVideoEncoderFactory {
    RTCDefaultVideoEncoderFactory *_defaultFactory;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _defaultFactory = [[RTCDefaultVideoEncoderFactory alloc] init];
    }
    return self;
}

- (BOOL)isVP9CodecInfo:(RTCVideoCodecInfo *)info
{
    return info != nil && [info.name caseInsensitiveCompare:@"VP9"] == NSOrderedSame;
}

- (BOOL)isH264CodecInfo:(RTCVideoCodecInfo *)info
{
    return info != nil && [info.name caseInsensitiveCompare:@"H264"] == NSOrderedSame;
}

- (id<RTCVideoEncoder>)createEncoder:(RTCVideoCodecInfo *)info
{
    if ([self isH264CodecInfo:info]) {
        return [[RTCVideoEncoderH264 alloc] initWithCodecInfo:info];
    }
    if ([self isVP9CodecInfo:info] && [RTCVideoEncoderVP9 isSupported]) {
        return [RTCVideoEncoderVP9 vp9Encoder];
    }
    return [_defaultFactory createEncoder:info];
}

- (NSArray<RTCVideoCodecInfo *> *)supportedCodecs
{
    NSArray<RTCVideoCodecInfo *> *supportedCodecs =
        MSCDefaultVideoEncoderFactorySupportedCodecs(_defaultFactory);
    supportedCodecs = MSCMergeCodecInfos(supportedCodecs, [RTCVideoEncoderH264 supportedCodecs]);
    if ([RTCVideoEncoderVP9 isSupported]) {
        supportedCodecs = MSCMergeCodecInfos(supportedCodecs, [RTCVideoEncoderVP9 supportedCodecs]);
    }
    return supportedCodecs;
}

- (NSArray<RTCVideoCodecInfo *> *)implementations
{
    return [self supportedCodecs];
}

- (id<RTCVideoEncoderSelector>)encoderSelector
{
    if ([_defaultFactory respondsToSelector:@selector(encoderSelector)]) {
        return [_defaultFactory encoderSelector];
    }
    return nil;
}

- (RTCVideoEncoderCodecSupport *)queryCodecSupport:(RTCVideoCodecInfo *)info
                                    scalabilityMode:(NSString *)scalabilityMode
{
    if ([self isH264CodecInfo:info]) {
        return [[RTCVideoEncoderCodecSupport alloc] initWithSupported:MSCCodecInfosContainCodec([RTCVideoEncoderH264 supportedCodecs], info)
                                                     isPowerEfficient:YES];
    }

    if ([self isVP9CodecInfo:info]) {
        return [[RTCVideoEncoderCodecSupport alloc] initWithSupported:[RTCVideoEncoderVP9 isSupported]
                                                     isPowerEfficient:NO];
    }

    if ([_defaultFactory respondsToSelector:@selector(queryCodecSupport:scalabilityMode:)]) {
        return [_defaultFactory queryCodecSupport:info scalabilityMode:scalabilityMode];
    }

    return [[RTCVideoEncoderCodecSupport alloc] initWithSupported:MSCCodecInfosContainCodec([self supportedCodecs], info)
                                                 isPowerEfficient:NO];
}

@end

@interface MSCVP9InclusiveVideoDecoderFactory : NSObject <RTCVideoDecoderFactory>
@end

@implementation MSCVP9InclusiveVideoDecoderFactory {
    RTCDefaultVideoDecoderFactory *_defaultFactory;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _defaultFactory = [[RTCDefaultVideoDecoderFactory alloc] init];
    }
    return self;
}

- (BOOL)isVP9CodecInfo:(RTCVideoCodecInfo *)info
{
    return info != nil && [info.name caseInsensitiveCompare:@"VP9"] == NSOrderedSame;
}

- (BOOL)isH264CodecInfo:(RTCVideoCodecInfo *)info
{
    return info != nil && [info.name caseInsensitiveCompare:@"H264"] == NSOrderedSame;
}

- (id<RTCVideoDecoder>)createDecoder:(RTCVideoCodecInfo *)info
{
    if ([self isH264CodecInfo:info]) {
        return [[RTCVideoDecoderH264 alloc] init];
    }
    if ([self isVP9CodecInfo:info] && [RTCVideoDecoderVP9 isSupported]) {
        return [RTCVideoDecoderVP9 vp9Decoder];
    }
    return [_defaultFactory createDecoder:info];
}

- (NSArray<RTCVideoCodecInfo *> *)supportedCodecs
{
    NSArray<RTCVideoCodecInfo *> *supportedCodecs = [_defaultFactory supportedCodecs];
    supportedCodecs = MSCMergeCodecInfos(supportedCodecs, [RTCVideoDecoderH264 supportedCodecs]);
    if ([RTCVideoDecoderVP9 isSupported]) {
        supportedCodecs = MSCMergeCodecInfos(supportedCodecs, [RTCVideoDecoderVP9 supportedCodecs]);
    }
    return supportedCodecs;
}

@end
#endif

NSString * MSCStubLibraryVersion(void) {
#if MSC_USE_REAL_BINDING
    return [NSString stringWithUTF8String:mediasoupclient::Version().c_str()];
#else
    return @"stub-0.1";
#endif
}

NSError * MSCStubNotImplementedError(NSString *operation) {
    NSString *description = [NSString stringWithFormat:@"%@ is not implemented yet", operation ?: @"Operation"];
    return [NSError errorWithDomain:MSCMediasoupErrorDomain
                           code:1001
                       userInfo:@{ NSLocalizedDescriptionKey: description }];
}

static NSError *MSCMakeInvalidStateError(NSString *description) {
    return [NSError errorWithDomain:MSCMediasoupErrorDomain
                           code:1002
                       userInfo:@{ NSLocalizedDescriptionKey: description ?: @"Invalid state" }];
}

static NSError *MSCMakeNativeError(NSString *description) {
    return [NSError errorWithDomain:MSCMediasoupErrorDomain
                           code:1003
                       userInfo:@{ NSLocalizedDescriptionKey: description ?: @"Native mediasoup error" }];
}

static NSError *MSCMakeNotLoadedError(void) {
    return MSCMakeInvalidStateError(@"The mediasoup device is not loaded yet.");
}

#if MSC_USE_REAL_BINDING
namespace {

std::string MSCStdStringFromNSString(NSString *value)
{
    return value != nil ? std::string(value.UTF8String ?: "") : std::string();
}

NSString *MSCNSStringFromStdString(const std::string &value)
{
    return [[NSString alloc] initWithUTF8String:value.c_str()];
}

NSString *MSCNSStringFromJSON(const json &value)
{
    return MSCNSStringFromStdString(value.dump());
}

json MSCParseJSONString(NSString *value, NSString *fieldName)
{
    NSString *trimmed = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0)
        throw std::runtime_error([[NSString stringWithFormat:@"%@ cannot be empty.", fieldName ?: @"JSON value"] UTF8String]);

    return json::parse(MSCStdStringFromNSString(trimmed));
}

json MSCParseOptionalJSONObject(NSString *value)
{
    if (value == nil)
        return json::object();

    NSString *trimmed = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0)
        return json::object();

    json parsed = json::parse(MSCStdStringFromNSString(trimmed));
    if (parsed.is_null())
        return json::object();
    if (!parsed.is_object())
        throw std::runtime_error("Optional JSON value must be a JSON object");

    return parsed;
}

std::string MSCJsonScalarToString(const json &value)
{
    if (value.is_string())
        return value.get<std::string>();
    if (value.is_number_integer())
        return std::to_string(value.get<long long>());
    if (value.is_number_unsigned())
        return std::to_string(value.get<unsigned long long>());
    if (value.is_number_float())
        return std::to_string(value.get<double>());
    if (value.is_boolean())
        return value.get<bool>() ? "true" : "false";
    return value.dump();
}

void MSCNormalizeRtcpFeedback(json &value);

void MSCNormalizeRtcpFeedbackArray(json &value)
{
    if (!value.is_array()) {
        value = json::array();
        return;
    }

    json normalized = json::array();
    for (auto entry : value) {
        if (!entry.is_object())
            continue;

        auto typeIt = entry.find("type");
        if (typeIt == entry.end() || typeIt->is_null())
            continue;

        if (!typeIt->is_string()) {
            entry["type"] = MSCJsonScalarToString(*typeIt);
        }

        if (!entry["type"].is_string() || entry["type"].get<std::string>().empty())
            continue;

        auto parameterIt = entry.find("parameter");
        if (parameterIt != entry.end()) {
            if (parameterIt->is_null()) {
                entry["parameter"] = "";
            } else if (!parameterIt->is_string()) {
                entry["parameter"] = MSCJsonScalarToString(*parameterIt);
            }
        }

        normalized.push_back(entry);
    }

    value = normalized;
}

void MSCNormalizeRtcpFeedback(json &value)
{
    if (value.is_object()) {
        auto feedbackIt = value.find("rtcpFeedback");
        if (feedbackIt != value.end())
            MSCNormalizeRtcpFeedbackArray(*feedbackIt);

        for (auto it = value.begin(); it != value.end(); ++it)
            MSCNormalizeRtcpFeedback(it.value());
        return;
    }

    if (value.is_array()) {
        for (auto &entry : value)
            MSCNormalizeRtcpFeedback(entry);
    }
}

bool MSCFindFirstNullTypePath(const json &value, const std::string &path, std::string &outPath)
{
    if (value.is_object()) {
        for (auto it = value.begin(); it != value.end(); ++it) {
            const std::string key = it.key();
            const std::string childPath = path.empty() ? key : (path + "." + key);
            if (key == "type" && it.value().is_null()) {
                outPath = childPath;
                return true;
            }

            if (MSCFindFirstNullTypePath(it.value(), childPath, outPath))
                return true;
        }
        return false;
    }

    if (value.is_array()) {
        for (size_t index = 0; index < value.size(); ++index) {
            const std::string childPath = path + "[" + std::to_string(index) + "]";
            if (MSCFindFirstNullTypePath(value[index], childPath, outPath))
                return true;
        }
    }

    return false;
}

NSString *MSCNullTypeDiagnostic(const json &value, NSString *label)
{
    std::string nullTypePath;
    if (!MSCFindFirstNullTypePath(value, std::string(), nullTypePath))
        return nil;

    NSString *field = label ?: @"json";
    return [NSString stringWithFormat:@"%@ has null type at path=%@", field, MSCNSStringFromStdString(nullTypePath)];
}

std::string MSCLowercase(std::string value)
{
    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char c) {
        return static_cast<char>(std::tolower(c));
    });
    return value;
}

bool MSCCodecMimeTypeEquals(const json &codec, const std::string &mimeType)
{
    auto mimeTypeIt = codec.find("mimeType");
    if (mimeTypeIt == codec.end() || !mimeTypeIt->is_string())
        return false;

    return MSCLowercase(mimeTypeIt->get<std::string>()) == mimeType;
}

bool MSCCodecKindEquals(const json &codec, const std::string &kind)
{
    auto kindIt = codec.find("kind");
    if (kindIt == codec.end() || !kindIt->is_string())
        return false;

    return MSCLowercase(kindIt->get<std::string>()) == kind;
}

bool MSCJsonNumberEquals(const json &value, int expected)
{
    if (value.is_number_integer())
        return value.get<int>() == expected;
    if (value.is_string()) {
        try {
            return std::stoi(value.get<std::string>()) == expected;
        }
        catch (...) {
            return false;
        }
    }
    return false;
}

bool MSCCodecHasPayloadType(const json &codecs, int payloadType)
{
    if (!codecs.is_array())
        return false;

    for (const auto &codec : codecs) {
        auto remotePayloadTypeIt = codec.find("remotePayloadType");
        if (remotePayloadTypeIt != codec.end() && MSCJsonNumberEquals(*remotePayloadTypeIt, payloadType))
            return true;

        auto preferredPayloadTypeIt = codec.find("preferredPayloadType");
        if (preferredPayloadTypeIt != codec.end() && MSCJsonNumberEquals(*preferredPayloadTypeIt, payloadType))
            return true;
    }

    return false;
}

const json *MSCFindRouterRtxForPayloadType(const json &routerCodecs, int payloadType)
{
    if (!routerCodecs.is_array())
        return nullptr;

    for (const auto &codec : routerCodecs) {
        if (!MSCCodecKindEquals(codec, "video") || !MSCCodecMimeTypeEquals(codec, "video/rtx"))
            continue;

        auto parametersIt = codec.find("parameters");
        if (parametersIt == codec.end() || !parametersIt->is_object())
            continue;

        auto aptIt = parametersIt->find("apt");
        if (aptIt != parametersIt->end() && MSCJsonNumberEquals(*aptIt, payloadType))
            return &codec;
    }

    return nullptr;
}

int MSCRequiredPayloadType(const json &codec, const char *fieldName)
{
    auto payloadTypeIt = codec.find(fieldName);
    if (payloadTypeIt == codec.end() || !payloadTypeIt->is_number_integer())
        throw std::runtime_error("RTP codec payload type must be an integer");
    return payloadTypeIt->get<int>();
}

json MSCCodecArrayOrEmpty(const json &capabilities)
{
    auto codecsIt = capabilities.find("codecs");
    if (codecsIt == capabilities.end() || !codecsIt->is_array())
        return json::array();
    return *codecsIt;
}

// libmediasoupclient exposes no setter for recomputed receive capabilities,
// so this mirrors Device's current private field layout. Revisit this if the
// linked libmediasoupclient binary or headers change.
struct MSCDevicePrivateFields
{
    bool loaded{ false };
    json extendedRtpCapabilities;
    json recvRtpCapabilities;
    std::map<std::string, bool> canProduceByKind;
    json sctpCapabilities;
};

MSCDevicePrivateFields *MSCPrivateFields(mediasoupclient::Device &device)
{
    return reinterpret_cast<MSCDevicePrivateFields *>(&device);
}

size_t MSCAugmentDeviceWithRouterH264(mediasoupclient::Device &device, const json &routerRtpCapabilities)
{
    if ([RTCVideoDecoderH264 supportedCodecs].count == 0)
        return 0;

    MSCDevicePrivateFields *fields = MSCPrivateFields(device);
    auto &extendedCodecs = fields->extendedRtpCapabilities["codecs"];
    if (!extendedCodecs.is_array())
        return 0;

    if (std::any_of(extendedCodecs.begin(), extendedCodecs.end(), [](const json &codec) {
        return MSCCodecKindEquals(codec, "video") && MSCCodecMimeTypeEquals(codec, "video/h264");
    })) {
        return 0;
    }

    json routerCodecs = MSCCodecArrayOrEmpty(routerRtpCapabilities);
    size_t added = 0;

    for (const auto &routerCodec : routerCodecs) {
        if (!MSCCodecKindEquals(routerCodec, "video") || !MSCCodecMimeTypeEquals(routerCodec, "video/h264"))
            continue;

        int payloadType = MSCRequiredPayloadType(routerCodec, "preferredPayloadType");
        if (MSCCodecHasPayloadType(extendedCodecs, payloadType))
            continue;

        json extendedCodec = {
            { "mimeType", routerCodec.value("mimeType", "video/H264") },
            { "kind", "video" },
            { "clockRate", routerCodec.value("clockRate", 90000) },
            { "localPayloadType", payloadType },
            { "localRtxPayloadType", nullptr },
            { "remotePayloadType", payloadType },
            { "remoteRtxPayloadType", nullptr },
            { "localParameters", routerCodec.value("parameters", json::object()) },
            { "remoteParameters", routerCodec.value("parameters", json::object()) },
            { "rtcpFeedback", routerCodec.value("rtcpFeedback", json::array()) }
        };

        const json *rtxCodec = MSCFindRouterRtxForPayloadType(routerCodecs, payloadType);
        if (rtxCodec != nullptr) {
            int rtxPayloadType = MSCRequiredPayloadType(*rtxCodec, "preferredPayloadType");
            extendedCodec["localRtxPayloadType"] = rtxPayloadType;
            extendedCodec["remoteRtxPayloadType"] = rtxPayloadType;
        }

        extendedCodecs.push_back(extendedCodec);
        added++;
    }

    if (added == 0)
        return 0;

    fields->recvRtpCapabilities = mediasoupclient::ortc::getRecvRtpCapabilities(fields->extendedRtpCapabilities);
    mediasoupclient::ortc::validateRtpCapabilities(fields->recvRtpCapabilities);
    fields->canProduceByKind["audio"] = mediasoupclient::ortc::canSend("audio", fields->extendedRtpCapabilities);
    fields->canProduceByKind["video"] = mediasoupclient::ortc::canSend("video", fields->extendedRtpCapabilities);

    NSLog(@"MediaSFU mediasoup wrapper added %zu H264 codec(s) to native device receive capabilities", added);
    return added;
}

NSError *MSCErrorFromException(const std::exception &exception)
{
    return MSCMakeNativeError([NSString stringWithUTF8String:exception.what()]);
}

template<typename T>
class MSCAsyncBridge
{
public:
    std::future<T> getFuture()
    {
        return this->promise.get_future();
    }

    void resolve(const T &value)
    {
        std::lock_guard<std::mutex> lock(this->mutex);
        if (this->completed)
            return;

        this->completed = true;
        this->promise.set_value(value);
    }

    void reject(NSError *error)
    {
        std::lock_guard<std::mutex> lock(this->mutex);
        if (this->completed)
            return;

        this->completed = true;
        NSString *message = error.localizedDescription ?: @"Unknown native callback failure";
        this->promise.set_exception(std::make_exception_ptr(std::runtime_error(message.UTF8String ?: "Unknown native callback failure")));
    }

private:
    std::promise<T> promise;
    std::mutex mutex;
    bool completed{ false };
};

template<>
class MSCAsyncBridge<void>
{
public:
    std::future<void> getFuture()
    {
        return this->promise.get_future();
    }

    void resolve()
    {
        std::lock_guard<std::mutex> lock(this->mutex);
        if (this->completed)
            return;

        this->completed = true;
        this->promise.set_value();
    }

    void reject(NSError *error)
    {
        std::lock_guard<std::mutex> lock(this->mutex);
        if (this->completed)
            return;

        this->completed = true;
        NSString *message = error.localizedDescription ?: @"Unknown native callback failure";
        this->promise.set_exception(std::make_exception_ptr(std::runtime_error(message.UTF8String ?: "Unknown native callback failure")));
    }

private:
    std::promise<void> promise;
    std::mutex mutex;
    bool completed{ false };
};

std::vector<webrtc::RtpEncodingParameters> MSCParseEncodingParameters(NSString *encodingsJson)
{
    std::vector<webrtc::RtpEncodingParameters> encodings;
    if (encodingsJson == nil)
        return encodings;

    NSString *trimmed = [encodingsJson stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0)
        return encodings;

    json value = json::parse(MSCStdStringFromNSString(trimmed));
    if (!value.is_array())
        throw std::runtime_error("encodingsJson must be a JSON array");

    for (const auto &entry : value)
    {
        if (!entry.is_object())
            throw std::runtime_error("Each encoding entry must be a JSON object");

        webrtc::RtpEncodingParameters encoding;

        if (auto it = entry.find("rid"); it != entry.end() && it->is_string())
            encoding.rid = it->get<std::string>();
        if (auto it = entry.find("active"); it != entry.end() && it->is_boolean())
            encoding.active = it->get<bool>();
        if (auto it = entry.find("maxBitrateBps"); it != entry.end() && it->is_number_integer())
            encoding.max_bitrate_bps = it->get<int>();
        else if (auto it = entry.find("maxBitrate"); it != entry.end() && it->is_number_integer())
            encoding.max_bitrate_bps = it->get<int>();
        if (auto it = entry.find("minBitrateBps"); it != entry.end() && it->is_number_integer())
            encoding.min_bitrate_bps = it->get<int>();
        else if (auto it = entry.find("minBitrate"); it != entry.end() && it->is_number_integer())
            encoding.min_bitrate_bps = it->get<int>();
        if (auto it = entry.find("maxFramerate"); it != entry.end() && it->is_number())
            encoding.max_framerate = it->get<double>();
        if (auto it = entry.find("scaleResolutionDownBy"); it != entry.end() && it->is_number())
            encoding.scale_resolution_down_by = it->get<double>();
        if (auto it = entry.find("scalabilityMode"); it != entry.end() && it->is_string())
            encoding.scalability_mode = it->get<std::string>();

        encodings.push_back(encoding);
    }

    return encodings;
}

RTCMediaStreamTrack *MSCWrapNativeTrack(webrtc::MediaStreamTrackInterface *track, RTCPeerConnectionFactory *factory)
{
    if (track == nullptr || factory == nil)
        return nil;

    webrtc::scoped_refptr<webrtc::MediaStreamTrackInterface> scopedTrack(track);
    return [RTCMediaStreamTrack mediaTrackForNativeTrack:scopedTrack factory:factory];
}

void MSCEnableWrappedTrack(id track)
{
    if (track == nil || ![track isKindOfClass:[RTCMediaStreamTrack class]])
        return;

    ((RTCMediaStreamTrack *)track).isEnabled = YES;
}

webrtc::MediaStreamTrackInterface *MSCRawNativeTrack(id trackObject)
{
    RTCMediaStreamTrack *track = (RTCMediaStreamTrack *)trackObject;
    if (track == nil || ![track isKindOfClass:[RTCMediaStreamTrack class]])
        throw std::runtime_error("Track must be an RTCMediaStreamTrack");

    return track.nativeTrack.get();
}

NSString *MSCStringFromDataState(webrtc::DataChannelInterface::DataState state)
{
    switch (state) {
        case webrtc::DataChannelInterface::DataState::kConnecting:
            return @"connecting";
        case webrtc::DataChannelInterface::DataState::kOpen:
            return @"open";
        case webrtc::DataChannelInterface::DataState::kClosing:
            return @"closing";
        case webrtc::DataChannelInterface::DataState::kClosed:
            return @"closed";
    }
}

void MSCEnsureNativeInitialized(void)
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mediasoupclient::Initialize();
    });
}

mediasoupclient::PeerConnection::Options MSCMakePeerConnectionOptions(RTCPeerConnectionFactory *factory)
{
    mediasoupclient::PeerConnection::Options options;
    options.factory = factory.nativeFactory.get();
    return options;
}

} // namespace
#endif

@implementation MSCMediasoupTransportConfiguration

- (instancetype)initWithIdentifier:(NSString *)identifier
             iceParametersJson:(NSString *)iceParametersJson
             iceCandidatesJson:(NSString *)iceCandidatesJson
            dtlsParametersJson:(NSString *)dtlsParametersJson
            sctpParametersJson:(NSString *)sctpParametersJson
               appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _iceParametersJson = [iceParametersJson copy];
        _iceCandidatesJson = [iceCandidatesJson copy];
        _dtlsParametersJson = [dtlsParametersJson copy];
        _sctpParametersJson = [sctpParametersJson copy];
        _appDataJson = [appDataJson copy];
    }
    return self;
}

@end

@implementation MSCMediasoupProduceOptions

- (instancetype)initWithEncodingsJson:(NSString *)encodingsJson
                  codecOptionsJson:(NSString *)codecOptionsJson
                         codecJson:(NSString *)codecJson
                       appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _encodingsJson = [encodingsJson copy];
        _codecOptionsJson = [codecOptionsJson copy];
        _codecJson = [codecJson copy];
        _appDataJson = [appDataJson copy];
    }
    return self;
}

@end

@implementation MSCMediasoupConsumeOptions

- (instancetype)initWithIdentifier:(NSString *)identifier
                        producerId:(NSString *)producerId
                              kind:(NSString *)kind
                 rtpParametersJson:(NSString *)rtpParametersJson
						appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _producerId = [producerId copy];
        _kind = [kind copy];
        _rtpParametersJson = [rtpParametersJson copy];
		_appDataJson = [appDataJson copy];
    }
    return self;
}

@end

@implementation MSCMediasoupProduceDataOptions

- (instancetype)initWithLabel:(NSString *)label
                         protocol:(NSString *)protocol
                          ordered:(BOOL)ordered
                 maxRetransmits:(NSNumber *)maxRetransmits
               maxPacketLifeTime:(NSNumber *)maxPacketLifeTime
                 appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _label = [label copy] ?: @"";
        _protocol = [protocol copy] ?: @"";
        _ordered = ordered;
        _maxRetransmits = maxRetransmits;
        _maxPacketLifeTime = maxPacketLifeTime;
        _appDataJson = [appDataJson copy];
    }
    return self;
}

@end

@implementation MSCMediasoupConsumeDataOptions

- (instancetype)initWithIdentifier:(NSString *)identifier
                    dataProducerId:(NSString *)dataProducerId
                         streamId:(uint16_t)streamId
                            label:(NSString *)label
                         protocol:(NSString *)protocol
                         appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _dataProducerId = [dataProducerId copy];
        _streamId = streamId;
        _label = [label copy] ?: @"";
        _protocol = [protocol copy] ?: @"";
        _appDataJson = [appDataJson copy];
    }
    return self;
}

@end

@interface MSCMediasoupTransportHandle ()

@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *connectionState;
@property (nonatomic, strong, readonly) MSCMediasoupTransportConfiguration *configuration;
@property (nonatomic, copy, nullable) MSCMediasoupConnectionStateHandler stateHandler;

- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration;
- (void)dispatchConnectionState:(NSString *)state;
- (BOOL)ensureConnectedWithHandler:(MSCMediasoupConnectHandler)handler error:(NSError **)error;
- (BOOL)validateJsonString:(NSString *)jsonString fieldName:(NSString *)fieldName error:(NSError **)error;

@end

@interface MSCSendTransportHandle ()

@property (nonatomic, copy, nullable) MSCMediasoupConnectHandler storedConnectHandler;
@property (nonatomic, copy, nullable) MSCMediasoupProduceHandler storedProduceHandler;
@property (nonatomic, copy, nullable) MSCMediasoupProduceDataHandler storedProduceDataHandler;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
                  nativeTransport:(mediasoupclient::SendTransport *)nativeTransport
            peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory;
- (void)setNativeListener:(void *)listener;
#endif

@end

@interface MSCRecvTransportHandle ()

@property (nonatomic, copy, nullable) MSCMediasoupConnectHandler storedConnectHandler;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
                  nativeTransport:(mediasoupclient::RecvTransport *)nativeTransport
            peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory;
- (void)setNativeListener:(void *)listener;
#endif

@end

@interface MSCMediasoupProducerHandle ()

@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *localId;
@property (nonatomic, copy, readwrite) NSString *kind;
@property (nonatomic, assign, readwrite, getter=isPaused) BOOL paused;
@property (nonatomic, assign, readwrite, getter=isClosed) BOOL closed;
@property (nonatomic, copy, readwrite) NSString *appDataJson;
@property (nonatomic, copy, readwrite) NSString *rtpParametersJson;
@property (nonatomic, assign, readwrite) NSUInteger maxSpatialLayer;
@property (nonatomic, strong, readwrite, nullable) id track;
@property (nonatomic, copy, nullable) MSCMediasoupProducerTransportCloseHandler transportCloseHandler;

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                         kind:(NSString *)kind
                 appDataJson:(NSString *)appDataJson
                 rtpParametersJson:(NSString *)rtpParametersJson
             maxSpatialLayer:(NSUInteger)maxSpatialLayer
                     track:(id)track;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeProducer:(mediasoupclient::Producer *)producer peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory;
- (void)setNativeListener:(void *)listener;
- (void)handleTransportClosed;
#endif

@end

@interface MSCMediasoupConsumerHandle ()

@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *localId;
@property (nonatomic, copy, readwrite) NSString *producerId;
@property (nonatomic, copy, readwrite) NSString *kind;
@property (nonatomic, assign, readwrite, getter=isPaused) BOOL paused;
@property (nonatomic, assign, readwrite, getter=isClosed) BOOL closed;
@property (nonatomic, copy, readwrite) NSString *appDataJson;
@property (nonatomic, copy, readwrite) NSString *rtpParametersJson;
@property (nonatomic, strong, readwrite, nullable) id track;
@property (nonatomic, copy, nullable) MSCMediasoupConsumerTransportCloseHandler transportCloseHandler;

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                 producerId:(NSString *)producerId
                         kind:(NSString *)kind
                 appDataJson:(NSString *)appDataJson
                 rtpParametersJson:(NSString *)rtpParametersJson
                     track:(id)track;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeConsumer:(mediasoupclient::Consumer *)consumer peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory;
- (void)setNativeListener:(void *)listener;
- (void)handleTransportClosed;
#endif

@end

@interface MSCMediasoupDataProducerHandle ()

@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *localId;
@property (nonatomic, copy, readwrite) NSString *sctpStreamParametersJson;
@property (nonatomic, copy, readwrite) NSString *readyState;
@property (nonatomic, copy, readwrite) NSString *label;
@property (nonatomic, copy, readwrite) NSString *protocolName;
@property (nonatomic, assign, readwrite) uint64_t bufferedAmount;
@property (nonatomic, copy, readwrite) NSString *appDataJson;
@property (nonatomic, assign, readwrite, getter=isClosed) BOOL closed;
@property (nonatomic, copy, nullable) MSCMediasoupDataProducerOpenHandler openHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataProducerCloseHandler closeHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataProducerBufferedAmountChangeHandler bufferedAmountChangeHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataProducerTransportCloseHandler transportCloseHandler;

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
         sctpStreamParametersJson:(NSString *)sctpStreamParametersJson
                 readyState:(NSString *)readyState
                         label:(NSString *)label
                 protocolName:(NSString *)protocolName
                 bufferedAmount:(uint64_t)bufferedAmount
                 appDataJson:(NSString *)appDataJson;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeDataProducer:(mediasoupclient::DataProducer *)dataProducer;
- (void)setNativeListener:(void *)listener;
- (void)dispatchOpen;
- (void)dispatchClose;
- (void)dispatchBufferedAmountChange:(uint64_t)sentDataSize;
- (void)dispatchTransportClose;
#endif

@end

@interface MSCMediasoupDataConsumerHandle ()

@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *localId;
@property (nonatomic, copy, readwrite) NSString *dataProducerId;
@property (nonatomic, copy, readwrite) NSString *sctpStreamParametersJson;
@property (nonatomic, copy, readwrite) NSString *readyState;
@property (nonatomic, copy, readwrite) NSString *label;
@property (nonatomic, copy, readwrite) NSString *protocolName;
@property (nonatomic, copy, readwrite) NSString *appDataJson;
@property (nonatomic, assign, readwrite, getter=isClosed) BOOL closed;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerStateHandler stateHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerConnectingHandler connectingHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerOpenHandler openHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerClosingHandler closingHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerCloseHandler closeHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerTransportCloseHandler transportCloseHandler;
@property (nonatomic, copy, nullable) MSCMediasoupDataConsumerMessageHandler messageHandler;

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                dataProducerId:(NSString *)dataProducerId
         sctpStreamParametersJson:(NSString *)sctpStreamParametersJson
                 readyState:(NSString *)readyState
                         label:(NSString *)label
                 protocolName:(NSString *)protocolName
                 appDataJson:(NSString *)appDataJson;

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeDataConsumer:(mediasoupclient::DataConsumer *)dataConsumer;
- (void)setNativeListener:(void *)listener;
- (void)dispatchState:(NSString *)state;
- (void)dispatchTransportClose;
- (void)dispatchMessageData:(NSData *)data binary:(BOOL)binary;
#endif

@end

#if MSC_USE_REAL_BINDING
class MSCNativeSendTransportListener final : public mediasoupclient::SendTransport::Listener
{
public:
    explicit MSCNativeSendTransportListener(__weak MSCSendTransportHandle *owner)
      : owner(owner)
    {
    }

    void SetOwner(__weak MSCSendTransportHandle *owner)
    {
        this->owner = owner;
    }

    std::future<void> OnConnect(mediasoupclient::Transport *, const json &dtlsParameters) override
    {
        auto bridge = std::make_shared<MSCAsyncBridge<void>>();
        auto future = bridge->getFuture();

        MSCSendTransportHandle *strongOwner = this->owner;
        if (strongOwner == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport handle is unavailable."));
            return future;
        }

        MSCMediasoupConnectHandler handler = strongOwner.storedConnectHandler;
        if (handler == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport connect handler is not set."));
            return future;
        }

        handler(
            MSCNSStringFromJSON(dtlsParameters),
            ^{ bridge->resolve(); },
            ^(NSError *error) { bridge->reject(error ?: MSCMakeNativeError(@"Send transport connect handler failed.")); });

        return future;
    }

    void OnConnectionStateChange(mediasoupclient::Transport *, const std::string &connectionState) override
    {
        MSCSendTransportHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchConnectionState:MSCNSStringFromStdString(connectionState)];
    }

    std::future<std::string> OnProduce(mediasoupclient::SendTransport *, const std::string &kind, json rtpParameters, const json &appData) override
    {
        auto bridge = std::make_shared<MSCAsyncBridge<std::string>>();
        auto future = bridge->getFuture();

        MSCSendTransportHandle *strongOwner = this->owner;
        if (strongOwner == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport handle is unavailable."));
            return future;
        }

        MSCMediasoupProduceHandler handler = strongOwner.storedProduceHandler;
        if (handler == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport produce handler is not set."));
            return future;
        }

        MSCNormalizeRtcpFeedback(rtpParameters);

        handler(
            MSCNSStringFromStdString(kind),
            MSCNSStringFromJSON(rtpParameters),
            MSCNSStringFromJSON(appData),
            ^(NSString *producerId) {
                NSString *resolved = [producerId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (resolved.length == 0) {
                    bridge->reject(MSCMakeInvalidStateError(@"Produce handler must return a producer id."));
                    return;
                }
                bridge->resolve(MSCStdStringFromNSString(resolved));
            },
            ^(NSError *error) { bridge->reject(error ?: MSCMakeNativeError(@"Send transport produce handler failed.")); });

        return future;
    }

        std::future<std::string> OnProduceData(
            mediasoupclient::SendTransport *,
            const json &sctpStreamParameters,
            const std::string &label,
            const std::string &protocol,
            const json &appData) override
    {
        auto bridge = std::make_shared<MSCAsyncBridge<std::string>>();
        auto future = bridge->getFuture();

        MSCSendTransportHandle *strongOwner = this->owner;
        if (strongOwner == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport handle is unavailable."));
            return future;
        }

        MSCMediasoupProduceDataHandler handler = strongOwner.storedProduceDataHandler;
        if (handler == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Send transport data produce handler is not set."));
            return future;
        }

        handler(
            MSCNSStringFromJSON(sctpStreamParameters),
            MSCNSStringFromStdString(label),
            MSCNSStringFromStdString(protocol),
            MSCNSStringFromJSON(appData),
            ^(NSString *dataProducerId) {
                NSString *resolved = [dataProducerId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (resolved.length == 0) {
                    bridge->reject(MSCMakeInvalidStateError(@"Produce data handler must return a data producer id."));
                    return;
                }
                bridge->resolve(MSCStdStringFromNSString(resolved));
            },
            ^(NSError *error) { bridge->reject(error ?: MSCMakeNativeError(@"Send transport data produce handler failed.")); });

        return future;
    }

private:
    __weak MSCSendTransportHandle *owner;
};

class MSCNativeRecvTransportListener final : public mediasoupclient::RecvTransport::Listener
{
public:
    explicit MSCNativeRecvTransportListener(__weak MSCRecvTransportHandle *owner)
      : owner(owner)
    {
    }

    void SetOwner(__weak MSCRecvTransportHandle *owner)
    {
        this->owner = owner;
    }

    std::future<void> OnConnect(mediasoupclient::Transport *, const json &dtlsParameters) override
    {
        auto bridge = std::make_shared<MSCAsyncBridge<void>>();
        auto future = bridge->getFuture();

        MSCRecvTransportHandle *strongOwner = this->owner;
        if (strongOwner == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Recv transport handle is unavailable."));
            return future;
        }

        MSCMediasoupConnectHandler handler = strongOwner.storedConnectHandler;
        if (handler == nil) {
            bridge->reject(MSCMakeInvalidStateError(@"Recv transport connect handler is not set."));
            return future;
        }

        handler(
            MSCNSStringFromJSON(dtlsParameters),
            ^{ bridge->resolve(); },
            ^(NSError *error) { bridge->reject(error ?: MSCMakeNativeError(@"Recv transport connect handler failed.")); });

        return future;
    }

    void OnConnectionStateChange(mediasoupclient::Transport *, const std::string &connectionState) override
    {
        MSCRecvTransportHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchConnectionState:MSCNSStringFromStdString(connectionState)];
    }

private:
    __weak MSCRecvTransportHandle *owner;
};

class MSCNativeProducerListener final : public mediasoupclient::Producer::Listener
{
public:
    void SetOwner(__weak MSCMediasoupProducerHandle *owner)
    {
        this->owner = owner;
    }

    void OnTransportClose(mediasoupclient::Producer *) override
    {
        MSCMediasoupProducerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner handleTransportClosed];
    }

private:
    __weak MSCMediasoupProducerHandle *owner{ nil };
};

class MSCNativeConsumerListener final : public mediasoupclient::Consumer::Listener
{
public:
    void SetOwner(__weak MSCMediasoupConsumerHandle *owner)
    {
        this->owner = owner;
    }

    void OnTransportClose(mediasoupclient::Consumer *) override
    {
        MSCMediasoupConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner handleTransportClosed];
    }

private:
    __weak MSCMediasoupConsumerHandle *owner{ nil };
};

class MSCNativeDataProducerListener final : public mediasoupclient::DataProducer::Listener
{
public:
    void SetOwner(__weak MSCMediasoupDataProducerHandle *owner)
    {
        this->owner = owner;
    }

    void OnOpen(mediasoupclient::DataProducer *) override
    {
        MSCMediasoupDataProducerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchOpen];
    }

    void OnClose(mediasoupclient::DataProducer *) override
    {
        MSCMediasoupDataProducerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchClose];
    }

    void OnBufferedAmountChange(mediasoupclient::DataProducer *, uint64_t sentDataSize) override
    {
        MSCMediasoupDataProducerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchBufferedAmountChange:sentDataSize];
    }

    void OnTransportClose(mediasoupclient::DataProducer *) override
    {
        MSCMediasoupDataProducerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchTransportClose];
    }

private:
    __weak MSCMediasoupDataProducerHandle *owner{ nil };
};

class MSCNativeDataConsumerListener final : public mediasoupclient::DataConsumer::Listener
{
public:
    void SetOwner(__weak MSCMediasoupDataConsumerHandle *owner)
    {
        this->owner = owner;
    }

    void OnConnecting(mediasoupclient::DataConsumer *) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchState:@"connecting"];
    }

    void OnOpen(mediasoupclient::DataConsumer *) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchState:@"open"];
    }

    void OnClosing(mediasoupclient::DataConsumer *) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchState:@"closing"];
    }

    void OnClose(mediasoupclient::DataConsumer *) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchState:@"closed"];
    }

    void OnMessage(mediasoupclient::DataConsumer *, const webrtc::DataBuffer &buffer) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner == nil)
            return;

        NSData *data = [NSData dataWithBytes:buffer.data.data() length:buffer.data.size()];
        [strongOwner dispatchMessageData:data ?: [NSData data] binary:buffer.binary];
    }

    void OnTransportClose(mediasoupclient::DataConsumer *) override
    {
        MSCMediasoupDataConsumerHandle *strongOwner = this->owner;
        if (strongOwner != nil)
            [strongOwner dispatchTransportClose];
    }

private:
    __weak MSCMediasoupDataConsumerHandle *owner{ nil };
};
#endif

@implementation MSCMediasoupTransportHandle

- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
{
    self = [super init];
    if (self) {
        _configuration = configuration;
        _identifier = [configuration.identifier copy];
        _connectionState = @"new";
    }
    return self;
}

- (void)close
{
    [self dispatchConnectionState:@"closed"];
}

- (void)setConnectionStateHandler:(MSCMediasoupConnectionStateHandler)handler
{
    self.stateHandler = handler;
}

- (void)simulateStateChange:(NSString *)state
{
    [self dispatchConnectionState:state];
}

- (void)dispatchConnectionState:(NSString *)state
{
    self.connectionState = [state copy];
    if (self.stateHandler != nil)
        self.stateHandler(state);
}

- (BOOL)isClosed
{
    return [self.connectionState isEqualToString:@"closed"];
}

- (nullable NSString *)statsJsonWithError:(NSError **)error
{
    return @"{}";
}

- (BOOL)restartIceWithIceParametersJson:(NSString *)iceParametersJson error:(NSError **)error
{
    return [self validateJsonString:iceParametersJson fieldName:@"iceParametersJson" error:error];
}

- (BOOL)updateIceServersWithIceServersJson:(NSString *)iceServersJson error:(NSError **)error
{
    return [self validateJsonString:iceServersJson fieldName:@"iceServersJson" error:error];
}

- (BOOL)ensureConnectedWithHandler:(MSCMediasoupConnectHandler)handler error:(NSError **)error
{
    if ([self.connectionState isEqualToString:@"closed"]) {
        if (error)
            *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"Transport %@ is closed.", self.identifier]);
        return NO;
    }

    if (![self.connectionState isEqualToString:@"new"])
        return YES;

    [self dispatchConnectionState:@"connecting"];

    if (handler != nil) {
        __block BOOL callbackInvoked = NO;
        __block NSError *callbackError = nil;

        handler(
            self.configuration.dtlsParametersJson,
            ^{
                callbackInvoked = YES;
            },
            ^(NSError *handlerError) {
                callbackError = handlerError;
            }
        );

        if (callbackError != nil) {
            [self dispatchConnectionState:@"failed"];
            if (error)
                *error = callbackError;
            return NO;
        }

        if (!callbackInvoked) {
            [self dispatchConnectionState:@"failed"];
            if (error)
                *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"Connect handler for transport %@ did not invoke callback.", self.identifier]);
            return NO;
        }
    }

    [self dispatchConnectionState:@"connected"];
    return YES;
}

- (BOOL)validateJsonString:(NSString *)jsonString fieldName:(NSString *)fieldName error:(NSError **)error
{
    NSString *trimmed = [jsonString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        if (error)
            *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"%@ cannot be empty.", fieldName ?: @"JSON value"]);
        return NO;
    }

    NSData *data = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
    if (data == nil) {
        if (error)
            *error = MSCMakeNativeError(@"Failed to encode JSON input.");
        return NO;
    }

    NSError *serializationError = nil;
    [NSJSONSerialization JSONObjectWithData:data options:0 error:&serializationError];
    if (serializationError != nil) {
        if (error)
            *error = MSCMakeNativeError(serializationError.localizedDescription ?: @"Invalid JSON input.");
        return NO;
    }

    return YES;
}

@end

@implementation MSCMediasoupProducerHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::Producer *_nativeProducer;
    MSCNativeProducerListener *_nativeListener;
    RTCPeerConnectionFactory *_peerConnectionFactory;
}
#endif

- (instancetype)initWithIdentifier:(NSString *)identifier kind:(NSString *)kind track:(id)track
{
    return [self initWithIdentifier:identifier
                         localId:identifier
                            kind:kind
                     appDataJson:@"{}"
                 rtpParametersJson:@"{}"
               maxSpatialLayer:0
                            track:track];
}

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                         kind:(NSString *)kind
                 appDataJson:(NSString *)appDataJson
                 rtpParametersJson:(NSString *)rtpParametersJson
             maxSpatialLayer:(NSUInteger)maxSpatialLayer
                     track:(id)track
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _localId = [localId copy] ?: [identifier copy];
        _kind = [kind copy];
        _paused = NO;
        _closed = NO;
        _appDataJson = [appDataJson copy] ?: @"{}";
        _rtpParametersJson = [rtpParametersJson copy] ?: @"{}";
        _maxSpatialLayer = maxSpatialLayer;
        _track = track;
    }
    return self;
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeProducer:(mediasoupclient::Producer *)producer peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory
{
    self = [super init];
    if (self) {
        _nativeProducer = producer;
        _nativeListener = nullptr;
        _peerConnectionFactory = peerConnectionFactory;
        _identifier = MSCNSStringFromStdString(producer->GetId());
        _localId = MSCNSStringFromStdString(producer->GetLocalId());
        _kind = MSCNSStringFromStdString(producer->GetKind());
        _paused = producer->IsPaused();
        _closed = producer->IsClosed();
        _appDataJson = MSCNSStringFromJSON(producer->GetAppData());
        _rtpParametersJson = MSCNSStringFromJSON(producer->GetRtpParameters());
        _maxSpatialLayer = producer->GetMaxSpatialLayer();
        _track = MSCWrapNativeTrack(producer->GetTrack(), peerConnectionFactory);
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeProducerListener *>(listener);
    if (_nativeListener != nullptr)
        _nativeListener->SetOwner(self);
}

- (void)handleTransportClosed
{
	self.closed = YES;
    self.paused = YES;
    if (self.transportCloseHandler != nil)
        self.transportCloseHandler();
}
#endif

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr)
        _nativeProducer->Close();
#endif
	self.closed = YES;
    self.paused = YES;
    self.track = nil;
}

- (void)pause
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr)
        _nativeProducer->Pause();
#endif
    self.paused = YES;
}

- (void)resume
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr)
        _nativeProducer->Resume();
#endif
    self.paused = NO;
}

- (nullable NSString *)statsJsonWithError:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr) {
        try {
            return MSCNSStringFromJSON(_nativeProducer->GetStats());
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif
    return @"{}";
}

- (BOOL)replaceTrack:(id)track error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr) {
        try {
            webrtc::MediaStreamTrackInterface *nativeTrack = MSCRawNativeTrack(track);
            _nativeProducer->ReplaceTrack(nativeTrack);
            self.track = track;
            self.paused = _nativeProducer->IsPaused();
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif

    if (self.track == nil && self.paused) {
        if (error)
            *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"Cannot replace track on closed producer %@.", self.identifier]);
        return NO;
    }

    self.track = track;
    return YES;
}

- (BOOL)setMaxSpatialLayer:(NSUInteger)maxSpatialLayer error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeProducer != nullptr) {
        try {
            _nativeProducer->SetMaxSpatialLayer(static_cast<uint8_t>(maxSpatialLayer));
            self.maxSpatialLayer = maxSpatialLayer;
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif
    self.maxSpatialLayer = maxSpatialLayer;
    return YES;
}

- (void)setTransportCloseHandler:(MSCMediasoupProducerTransportCloseHandler)handler
{
    self.transportCloseHandler = handler;
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeListener;
    delete _nativeProducer;
#endif
}

@end

@implementation MSCMediasoupConsumerHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::Consumer *_nativeConsumer;
    MSCNativeConsumerListener *_nativeListener;
    RTCPeerConnectionFactory *_peerConnectionFactory;
}
#endif

- (instancetype)initWithIdentifier:(NSString *)identifier kind:(NSString *)kind track:(id)track
{
    return [self initWithIdentifier:identifier
                         localId:identifier
                     producerId:@""
                            kind:kind
                     appDataJson:@"{}"
                 rtpParametersJson:@"{}"
                            track:track];
}

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                 producerId:(NSString *)producerId
                         kind:(NSString *)kind
                 appDataJson:(NSString *)appDataJson
                 rtpParametersJson:(NSString *)rtpParametersJson
                     track:(id)track
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _localId = [localId copy] ?: [identifier copy];
        _producerId = [producerId copy] ?: @"";
        _kind = [kind copy];
        _paused = NO;
        _closed = NO;
        _appDataJson = [appDataJson copy] ?: @"{}";
        _rtpParametersJson = [rtpParametersJson copy] ?: @"{}";
        _track = track;
    }
    return self;
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeConsumer:(mediasoupclient::Consumer *)consumer peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory
{
    self = [super init];
    if (self) {
        _nativeConsumer = consumer;
        _nativeListener = nullptr;
        _peerConnectionFactory = peerConnectionFactory;
        _identifier = MSCNSStringFromStdString(consumer->GetId());
        _localId = MSCNSStringFromStdString(consumer->GetLocalId());
        _producerId = MSCNSStringFromStdString(consumer->GetProducerId());
        _kind = MSCNSStringFromStdString(consumer->GetKind());
        _paused = consumer->IsPaused();
        _closed = consumer->IsClosed();
        _appDataJson = MSCNSStringFromJSON(consumer->GetAppData());
        _rtpParametersJson = MSCNSStringFromJSON(consumer->GetRtpParameters());
        _track = MSCWrapNativeTrack(consumer->GetTrack(), peerConnectionFactory);
        MSCEnableWrappedTrack(_track);
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeConsumerListener *>(listener);
    if (_nativeListener != nullptr)
        _nativeListener->SetOwner(self);
}

- (void)handleTransportClosed
{
	self.closed = YES;
    self.paused = YES;
    if (self.transportCloseHandler != nil)
        self.transportCloseHandler();
}
#endif

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeConsumer != nullptr)
        _nativeConsumer->Close();
#endif
	self.closed = YES;
    self.paused = YES;
}

- (void)pause
{
#if MSC_USE_REAL_BINDING
    if (_nativeConsumer != nullptr)
        _nativeConsumer->Pause();
#endif
    self.paused = YES;
}

- (void)resume
{
#if MSC_USE_REAL_BINDING
    if (_nativeConsumer != nullptr)
        _nativeConsumer->Resume();
    MSCEnableWrappedTrack(self.track);
#endif
    self.paused = NO;
}

- (nullable NSString *)statsJsonWithError:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeConsumer != nullptr) {
        try {
            return MSCNSStringFromJSON(_nativeConsumer->GetStats());
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif
    return @"{}";
}

- (void)setTransportCloseHandler:(MSCMediasoupConsumerTransportCloseHandler)handler
{
    self.transportCloseHandler = handler;
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeListener;
    delete _nativeConsumer;
#endif
}

@end

@implementation MSCMediasoupDataProducerHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::DataProducer *_nativeDataProducer;
    MSCNativeDataProducerListener *_nativeListener;
}
#endif

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
         sctpStreamParametersJson:(NSString *)sctpStreamParametersJson
                 readyState:(NSString *)readyState
                         label:(NSString *)label
                 protocolName:(NSString *)protocolName
                 bufferedAmount:(uint64_t)bufferedAmount
                 appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _localId = [localId copy] ?: [identifier copy];
        _sctpStreamParametersJson = [sctpStreamParametersJson copy] ?: @"{}";
        _readyState = [readyState copy] ?: @"open";
        _label = [label copy] ?: @"";
        _protocolName = [protocolName copy] ?: @"";
        _bufferedAmount = bufferedAmount;
        _appDataJson = [appDataJson copy] ?: @"{}";
        _closed = [readyState isEqualToString:@"closed"];
    }
    return self;
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeDataProducer:(mediasoupclient::DataProducer *)dataProducer
{
    self = [super init];
    if (self) {
        _nativeDataProducer = dataProducer;
        _nativeListener = nullptr;
        _identifier = MSCNSStringFromStdString(dataProducer->GetId());
        _localId = MSCNSStringFromStdString(dataProducer->GetLocalId());
        _sctpStreamParametersJson = MSCNSStringFromJSON(dataProducer->GetSctpStreamParameters());
        _readyState = MSCStringFromDataState(dataProducer->GetReadyState());
        _label = MSCNSStringFromStdString(dataProducer->GetLabel());
        _protocolName = MSCNSStringFromStdString(dataProducer->GetProtocol());
        _bufferedAmount = dataProducer->GetBufferedAmount();
        _appDataJson = MSCNSStringFromJSON(dataProducer->GetAppData());
        _closed = dataProducer->IsClosed();
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeDataProducerListener *>(listener);
    if (_nativeListener != nullptr)
        _nativeListener->SetOwner(self);
}

- (void)dispatchOpen
{
    self.readyState = @"open";
    self.closed = NO;
    if (self.openHandler != nil)
        self.openHandler();
}

- (void)dispatchClose
{
    self.readyState = @"closed";
    self.closed = YES;
    if (self.closeHandler != nil)
        self.closeHandler();
}

- (void)dispatchBufferedAmountChange:(uint64_t)sentDataSize
{
    self.bufferedAmount = _nativeDataProducer != nullptr ? _nativeDataProducer->GetBufferedAmount() : self.bufferedAmount;
    if (self.bufferedAmountChangeHandler != nil)
        self.bufferedAmountChangeHandler(sentDataSize);
}

- (void)dispatchTransportClose
{
    self.readyState = @"closed";
    self.closed = YES;
    if (self.transportCloseHandler != nil)
        self.transportCloseHandler();
}
#endif

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeDataProducer != nullptr)
        _nativeDataProducer->Close();
#endif
    self.readyState = @"closed";
    self.closed = YES;
}

- (void)sendData:(NSData *)data binary:(BOOL)binary
{
#if MSC_USE_REAL_BINDING
    if (_nativeDataProducer != nullptr) {
        webrtc::CopyOnWriteBuffer buffer(static_cast<const uint8_t *>(data.bytes), data.length);
        _nativeDataProducer->Send(webrtc::DataBuffer(buffer, binary));
        self.bufferedAmount = _nativeDataProducer->GetBufferedAmount();
        return;
    }
#endif
    self.bufferedAmount += data.length;
    if (self.bufferedAmountChangeHandler != nil)
        self.bufferedAmountChangeHandler(data.length);
}

- (void)setOpenHandler:(MSCMediasoupDataProducerOpenHandler)handler
{
    self.openHandler = handler;
}

- (void)setCloseHandler:(MSCMediasoupDataProducerCloseHandler)handler
{
    self.closeHandler = handler;
}

- (void)setBufferedAmountChangeHandler:(MSCMediasoupDataProducerBufferedAmountChangeHandler)handler
{
    self.bufferedAmountChangeHandler = handler;
}

- (void)setTransportCloseHandler:(MSCMediasoupDataProducerTransportCloseHandler)handler
{
    self.transportCloseHandler = handler;
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeListener;
    delete _nativeDataProducer;
#endif
}

@end

@implementation MSCMediasoupDataConsumerHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::DataConsumer *_nativeDataConsumer;
    MSCNativeDataConsumerListener *_nativeListener;
}
#endif

- (instancetype)initWithIdentifier:(NSString *)identifier
                     localId:(NSString *)localId
                dataProducerId:(NSString *)dataProducerId
         sctpStreamParametersJson:(NSString *)sctpStreamParametersJson
                 readyState:(NSString *)readyState
                         label:(NSString *)label
                 protocolName:(NSString *)protocolName
                 appDataJson:(NSString *)appDataJson
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _localId = [localId copy] ?: [identifier copy];
        _dataProducerId = [dataProducerId copy];
        _sctpStreamParametersJson = [sctpStreamParametersJson copy] ?: @"{}";
        _readyState = [readyState copy] ?: @"open";
        _label = [label copy] ?: @"";
        _protocolName = [protocolName copy] ?: @"";
        _appDataJson = [appDataJson copy] ?: @"{}";
        _closed = [readyState isEqualToString:@"closed"];
    }
    return self;
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithNativeDataConsumer:(mediasoupclient::DataConsumer *)dataConsumer
{
    self = [super init];
    if (self) {
        _nativeDataConsumer = dataConsumer;
        _nativeListener = nullptr;
        _identifier = MSCNSStringFromStdString(dataConsumer->GetId());
        _localId = MSCNSStringFromStdString(dataConsumer->GetLocalId());
        _dataProducerId = MSCNSStringFromStdString(dataConsumer->GetDataProducerId());
        _sctpStreamParametersJson = MSCNSStringFromJSON(dataConsumer->GetSctpStreamParameters());
        _readyState = MSCStringFromDataState(dataConsumer->GetReadyState());
        _label = MSCNSStringFromStdString(dataConsumer->GetLabel());
        _protocolName = MSCNSStringFromStdString(dataConsumer->GetProtocol());
        _appDataJson = MSCNSStringFromJSON(dataConsumer->GetAppData());
        _closed = dataConsumer->IsClosed();
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeDataConsumerListener *>(listener);
    if (_nativeListener != nullptr)
        _nativeListener->SetOwner(self);
}

- (void)dispatchState:(NSString *)state
{
    self.readyState = [state copy];
    self.closed = [state isEqualToString:@"closed"];
    if (self.stateHandler != nil)
        self.stateHandler(state);

    if ([state isEqualToString:@"connecting"]) {
        if (self.connectingHandler != nil)
            self.connectingHandler();
    }
    else if ([state isEqualToString:@"open"]) {
        if (self.openHandler != nil)
            self.openHandler();
    }
    else if ([state isEqualToString:@"closing"]) {
        if (self.closingHandler != nil)
            self.closingHandler();
    }
    else if ([state isEqualToString:@"closed"]) {
        if (self.closeHandler != nil)
            self.closeHandler();
    }
}

- (void)dispatchTransportClose
{
    self.readyState = @"closed";
    self.closed = YES;
    if (self.stateHandler != nil)
        self.stateHandler(@"closed");
    if (self.transportCloseHandler != nil)
        self.transportCloseHandler();
}

- (void)dispatchMessageData:(NSData *)data binary:(BOOL)binary
{
    if (self.messageHandler != nil)
        self.messageHandler(data, binary);
}
#endif

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeDataConsumer != nullptr)
        _nativeDataConsumer->Close();
#endif
    self.readyState = @"closed";
    self.closed = YES;
}

- (void)setStateHandler:(MSCMediasoupDataConsumerStateHandler)handler
{
    self.stateHandler = handler;
}

- (void)setConnectingHandler:(MSCMediasoupDataConsumerConnectingHandler)handler
{
    self.connectingHandler = handler;
}

- (void)setOpenHandler:(MSCMediasoupDataConsumerOpenHandler)handler
{
    self.openHandler = handler;
}

- (void)setClosingHandler:(MSCMediasoupDataConsumerClosingHandler)handler
{
    self.closingHandler = handler;
}

- (void)setCloseHandler:(MSCMediasoupDataConsumerCloseHandler)handler
{
    self.closeHandler = handler;
}

- (void)setTransportCloseHandler:(MSCMediasoupDataConsumerTransportCloseHandler)handler
{
    self.transportCloseHandler = handler;
}

- (void)setMessageHandler:(MSCMediasoupDataConsumerMessageHandler)handler
{
    self.messageHandler = handler;
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeListener;
    delete _nativeDataConsumer;
#endif
}

@end

@implementation MSCSendTransportHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::SendTransport *_nativeTransport;
    MSCNativeSendTransportListener *_nativeListener;
    RTCPeerConnectionFactory *_peerConnectionFactory;
}
#endif

- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
{
    return [super initWithConfiguration:configuration];
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
                  nativeTransport:(mediasoupclient::SendTransport *)nativeTransport
            peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory
{
    self = [super initWithConfiguration:configuration];
    if (self) {
        _nativeTransport = nativeTransport;
        _nativeListener = nullptr;
        _peerConnectionFactory = peerConnectionFactory;
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeSendTransportListener *>(listener);
}
#endif

- (void)setConnectHandler:(MSCMediasoupConnectHandler)handler
{
    self.storedConnectHandler = handler;
}

- (void)setProduceHandler:(MSCMediasoupProduceHandler)handler
{
    self.storedProduceHandler = handler;
}

- (void)setProduceDataHandler:(MSCMediasoupProduceDataHandler)handler
{
	self.storedProduceDataHandler = handler;
}

- (MSCMediasoupProducerHandle *)produceWithTrack:(id)track options:(MSCMediasoupProduceOptions *)options error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        NSString *diagnostics = nil;
        try {
            webrtc::MediaStreamTrackInterface *nativeTrack = MSCRawNativeTrack(track);
            auto encodings = MSCParseEncodingParameters(options.encodingsJson);
            auto codecOptions = MSCParseOptionalJSONObject(options.codecOptionsJson);
            auto codec = MSCParseOptionalJSONObject(options.codecJson);
            auto appData = MSCParseOptionalJSONObject(options.appDataJson);
            MSCNormalizeRtcpFeedback(codecOptions);
            MSCNormalizeRtcpFeedback(codec);
            MSCNormalizeRtcpFeedback(appData);

            NSMutableArray<NSString *> *issues = [NSMutableArray arrayWithCapacity:3];
            NSString *codecOptionsIssue = MSCNullTypeDiagnostic(codecOptions, @"codecOptionsJson");
            if (codecOptionsIssue.length > 0)
                [issues addObject:codecOptionsIssue];

            NSString *codecIssue = MSCNullTypeDiagnostic(codec, @"codecJson");
            if (codecIssue.length > 0)
                [issues addObject:codecIssue];

            NSString *appDataIssue = MSCNullTypeDiagnostic(appData, @"appDataJson");
            if (appDataIssue.length > 0)
                [issues addObject:appDataIssue];

            if (issues.count > 0)
                diagnostics = [issues componentsJoinedByString:@"; "];

            auto listener = std::make_unique<MSCNativeProducerListener>();
            mediasoupclient::Producer *producer = _nativeTransport->Produce(
              listener.get(),
              nativeTrack,
              encodings.empty() ? nullptr : &encodings,
              codecOptions.empty() ? nullptr : &codecOptions,
              codec.empty() ? nullptr : &codec,
              appData);

            MSCMediasoupProducerHandle *handle = [[MSCMediasoupProducerHandle alloc] initWithNativeProducer:producer
                                                         peerConnectionFactory:_peerConnectionFactory];
            [handle setNativeListener:listener.release()];
            return handle;
        }
        catch (const std::exception &exception) {
            if (error) {
                NSString *baseMessage = [NSString stringWithUTF8String:exception.what() ?: "native produce failed"];
                if (diagnostics.length > 0)
                    *error = MSCMakeNativeError([NSString stringWithFormat:@"%@ | diagnostics: %@", baseMessage, diagnostics]);
                else
                    *error = MSCMakeNativeError(baseMessage);
            }
            return nil;
        }
    }
#endif

    if (![self ensureConnectedWithHandler:self.storedConnectHandler error:error])
        return nil;

    NSString *kind = @"video";
    __block NSString *producerId = [[NSUUID UUID] UUIDString];

    if (self.storedProduceHandler != nil) {
        __block BOOL callbackInvoked = NO;
        __block NSError *callbackError = nil;

        self.storedProduceHandler(
            kind,
            options.encodingsJson ?: @"{}",
            options.appDataJson,
            ^(NSString *resolvedProducerId) {
                callbackInvoked = YES;
                if (resolvedProducerId.length > 0)
                    producerId = resolvedProducerId;
            },
            ^(NSError *handlerError) {
                callbackError = handlerError;
            });

        if (callbackError != nil) {
            if (error)
                *error = callbackError;
            return nil;
        }

        if (!callbackInvoked) {
            if (error)
                *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"Produce handler for transport %@ did not invoke callback.", self.identifier]);
            return nil;
        }
    }

    return [[MSCMediasoupProducerHandle alloc] initWithIdentifier:producerId
                                             localId:producerId
                                                kind:kind
                                         appDataJson:options.appDataJson ?: @"{}"
                                     rtpParametersJson:options.encodingsJson ?: @"{}"
                                     maxSpatialLayer:0
                                             track:track];
}

- (MSCMediasoupDataProducerHandle *)produceDataWithOptions:(MSCMediasoupProduceDataOptions *)options error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto appData = MSCParseOptionalJSONObject(options.appDataJson);

            auto listener = std::make_unique<MSCNativeDataProducerListener>();
            mediasoupclient::DataProducer *dataProducer = _nativeTransport->ProduceData(
                listener.get(),
                MSCStdStringFromNSString(options.label),
                MSCStdStringFromNSString(options.protocol),
                options.ordered,
                options.maxRetransmits != nil ? options.maxRetransmits.intValue : 0,
                options.maxPacketLifeTime != nil ? options.maxPacketLifeTime.intValue : 0,
                appData);

            MSCMediasoupDataProducerHandle *handle = [[MSCMediasoupDataProducerHandle alloc] initWithNativeDataProducer:dataProducer];
            [handle setNativeListener:listener.release()];
            return handle;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif

    if (![self ensureConnectedWithHandler:self.storedConnectHandler error:error])
        return nil;

    __block NSString *dataProducerId = [[NSUUID UUID] UUIDString];
    if (self.storedProduceDataHandler != nil) {
        __block BOOL callbackInvoked = NO;
        __block NSError *callbackError = nil;

        self.storedProduceDataHandler(
            @"{}",
            options.label,
            options.protocol,
            options.appDataJson,
            ^(NSString *resolvedDataProducerId) {
                callbackInvoked = YES;
                if (resolvedDataProducerId.length > 0)
                    dataProducerId = resolvedDataProducerId;
            },
            ^(NSError *handlerError) {
                callbackError = handlerError;
            });

        if (callbackError != nil) {
            if (error)
                *error = callbackError;
            return nil;
        }

        if (!callbackInvoked) {
            if (error)
                *error = MSCMakeInvalidStateError([NSString stringWithFormat:@"Produce data handler for transport %@ did not invoke callback.", self.identifier]);
            return nil;
        }
    }

    return [[MSCMediasoupDataProducerHandle alloc] initWithIdentifier:dataProducerId
                                             localId:dataProducerId
                                     sctpStreamParametersJson:@"{}"
                                         readyState:@"open"
                                             label:options.label
                                     protocolName:options.protocol
                                     bufferedAmount:0
                                     appDataJson:options.appDataJson ?: @"{}"];
}

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr)
        _nativeTransport->Close();
#endif
    [super close];
}

- (nullable NSString *)statsJsonWithError:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            return MSCNSStringFromJSON(_nativeTransport->GetStats());
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif
    return [super statsJsonWithError:error];
}

- (BOOL)restartIceWithIceParametersJson:(NSString *)iceParametersJson error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto iceParameters = MSCParseJSONString(iceParametersJson, @"iceParametersJson");
            _nativeTransport->RestartIce(iceParameters);
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif
    return [super restartIceWithIceParametersJson:iceParametersJson error:error];
}

- (BOOL)updateIceServersWithIceServersJson:(NSString *)iceServersJson error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto iceServers = MSCParseJSONString(iceServersJson, @"iceServersJson");
            _nativeTransport->UpdateIceServers(iceServers);
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif
    return [super updateIceServersWithIceServersJson:iceServersJson error:error];
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeTransport;
    delete _nativeListener;
#endif
}

@end

@implementation MSCRecvTransportHandle

#if MSC_USE_REAL_BINDING
{
    mediasoupclient::RecvTransport *_nativeTransport;
    MSCNativeRecvTransportListener *_nativeListener;
    RTCPeerConnectionFactory *_peerConnectionFactory;
}
#endif

- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
{
    return [super initWithConfiguration:configuration];
}

#if MSC_USE_REAL_BINDING
- (instancetype)initWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration
                  nativeTransport:(mediasoupclient::RecvTransport *)nativeTransport
            peerConnectionFactory:(RTCPeerConnectionFactory *)peerConnectionFactory
{
    self = [super initWithConfiguration:configuration];
    if (self) {
        _nativeTransport = nativeTransport;
        _nativeListener = nullptr;
        _peerConnectionFactory = peerConnectionFactory;
    }
    return self;
}

- (void)setNativeListener:(void *)listener
{
    _nativeListener = static_cast<MSCNativeRecvTransportListener *>(listener);
}
#endif

- (void)setConnectHandler:(MSCMediasoupConnectHandler)handler
{
    self.storedConnectHandler = handler;
}

- (MSCMediasoupConsumerHandle *)consumeWithOptions:(MSCMediasoupConsumeOptions *)options error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto rtpParameters = MSCParseJSONString(options.rtpParametersJson, @"rtpParametersJson");
            MSCNormalizeRtcpFeedback(rtpParameters);

            auto listener = std::make_unique<MSCNativeConsumerListener>();
            mediasoupclient::Consumer *consumer = _nativeTransport->Consume(
              listener.get(),
              MSCStdStringFromNSString(options.identifier),
              MSCStdStringFromNSString(options.producerId),
              MSCStdStringFromNSString(options.kind),
              &rtpParameters,
              MSCParseOptionalJSONObject(options.appDataJson));

            MSCMediasoupConsumerHandle *handle = [[MSCMediasoupConsumerHandle alloc] initWithNativeConsumer:consumer
                                                         peerConnectionFactory:_peerConnectionFactory];
            [handle setNativeListener:listener.release()];
            return handle;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif

    if (![self ensureConnectedWithHandler:self.storedConnectHandler error:error])
        return nil;

    return [[MSCMediasoupConsumerHandle alloc] initWithIdentifier:options.identifier
                                             localId:options.identifier
                                         producerId:options.producerId
                                            kind:options.kind
                                     appDataJson:options.appDataJson ?: @"{}"
                                     rtpParametersJson:options.rtpParametersJson
                                             track:nil];
}

- (MSCMediasoupDataConsumerHandle *)consumeDataWithOptions:(MSCMediasoupConsumeDataOptions *)options error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto appData = MSCParseOptionalJSONObject(options.appDataJson);

            auto listener = std::make_unique<MSCNativeDataConsumerListener>();
            mediasoupclient::DataConsumer *dataConsumer = _nativeTransport->ConsumeData(
                listener.get(),
                MSCStdStringFromNSString(options.identifier),
                MSCStdStringFromNSString(options.dataProducerId),
                options.streamId,
                MSCStdStringFromNSString(options.label),
                MSCStdStringFromNSString(options.protocol),
                appData);

            MSCMediasoupDataConsumerHandle *handle = [[MSCMediasoupDataConsumerHandle alloc] initWithNativeDataConsumer:dataConsumer];
            [handle setNativeListener:listener.release()];
            return handle;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif

    if (![self ensureConnectedWithHandler:self.storedConnectHandler error:error])
        return nil;

    return [[MSCMediasoupDataConsumerHandle alloc] initWithIdentifier:options.identifier
                                             localId:options.identifier
                                     dataProducerId:options.dataProducerId
                                     sctpStreamParametersJson:@"{}"
                                         readyState:@"open"
                                             label:options.label
                                     protocolName:options.protocol
                                     appDataJson:options.appDataJson ?: @"{}"];
}

- (void)close
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr)
        _nativeTransport->Close();
#endif
    [super close];
}

- (nullable NSString *)statsJsonWithError:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            return MSCNSStringFromJSON(_nativeTransport->GetStats());
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return nil;
        }
    }
#endif
    return [super statsJsonWithError:error];
}

- (BOOL)restartIceWithIceParametersJson:(NSString *)iceParametersJson error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto iceParameters = MSCParseJSONString(iceParametersJson, @"iceParametersJson");
            _nativeTransport->RestartIce(iceParameters);
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif
    return [super restartIceWithIceParametersJson:iceParametersJson error:error];
}

- (BOOL)updateIceServersWithIceServersJson:(NSString *)iceServersJson error:(NSError **)error
{
#if MSC_USE_REAL_BINDING
    if (_nativeTransport != nullptr) {
        try {
            auto iceServers = MSCParseJSONString(iceServersJson, @"iceServersJson");
            _nativeTransport->UpdateIceServers(iceServers);
            return YES;
        }
        catch (const std::exception &exception) {
            if (error)
                *error = MSCErrorFromException(exception);
            return NO;
        }
    }
#endif
    return [super updateIceServersWithIceServersJson:iceServersJson error:error];
}

- (void)dealloc
{
#if MSC_USE_REAL_BINDING
    delete _nativeTransport;
    delete _nativeListener;
#endif
}

@end

@interface MSCMediasoupDeviceHandle ()

@property (nonatomic, assign, readwrite, getter=isLoaded) BOOL loaded;
@property (nonatomic, copy, readwrite, nullable) NSString *routerRtpCapabilitiesJson;

@end

@implementation MSCMediasoupDeviceHandle

#if MSC_USE_REAL_BINDING
{
    std::unique_ptr<mediasoupclient::Device> _nativeDevice;
    RTCPeerConnectionFactory *_peerConnectionFactory;
    id _videoEncoderFactory;
    id _videoDecoderFactory;
}
#endif

- (instancetype)init
{
    self = [super init];
    if (self) {
        _loaded = NO;
#if MSC_USE_REAL_BINDING
        MSCEnsureNativeInitialized();
    _videoEncoderFactory = [[MSCVP9InclusiveVideoEncoderFactory alloc] init];
    _videoDecoderFactory = [[MSCVP9InclusiveVideoDecoderFactory alloc] init];
    _peerConnectionFactory = [[RTCPeerConnectionFactory alloc] initWithEncoderFactory:_videoEncoderFactory
                                      decoderFactory:_videoDecoderFactory];
        _nativeDevice = std::make_unique<mediasoupclient::Device>();
#endif
    }
    return self;
}

- (NSString *)libraryVersion
{
    return MSCStubLibraryVersion();
}

- (RTCPeerConnectionFactory *)peerConnectionFactory
{
#if MSC_USE_REAL_BINDING
    return _peerConnectionFactory;
#else
    return nil;
#endif
}

- (BOOL)loadWithRouterRtpCapabilitiesJson:(NSString *)routerRtpCapabilitiesJson error:(NSError **)error
{
    NSString *trimmed = [routerRtpCapabilitiesJson stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        if (error)
            *error = MSCMakeInvalidStateError(@"Router RTP capabilities JSON cannot be empty.");
        return NO;
    }

#if MSC_USE_REAL_BINDING
    NSString *diagnostics = nil;
    try {
        auto routerRtpCapabilities = MSCParseJSONString(routerRtpCapabilitiesJson, @"routerRtpCapabilitiesJson");
        MSCNormalizeRtcpFeedback(routerRtpCapabilities);
        diagnostics = MSCNullTypeDiagnostic(routerRtpCapabilities, @"routerRtpCapabilitiesJson");
        auto options = MSCMakePeerConnectionOptions(_peerConnectionFactory);
        _nativeDevice->Load(routerRtpCapabilities, &options);
        MSCAugmentDeviceWithRouterH264(*_nativeDevice, routerRtpCapabilities);
        self.routerRtpCapabilitiesJson = [routerRtpCapabilitiesJson copy];
        self.loaded = YES;
        return YES;
    }
    catch (const std::exception &exception) {
        if (error) {
            NSString *baseMessage = [NSString stringWithUTF8String:exception.what() ?: "native load failed"];
            if (diagnostics.length > 0)
                *error = MSCMakeNativeError([NSString stringWithFormat:@"%@ | diagnostics: %@", baseMessage, diagnostics]);
            else
                *error = MSCMakeNativeError(baseMessage);
        }
        return NO;
    }
#else
    self.routerRtpCapabilitiesJson = routerRtpCapabilitiesJson;
    self.loaded = YES;
    return YES;
#endif
}

- (nullable NSString *)rtpCapabilitiesJsonWithError:(NSError **)error
{
    if (!self.loaded) {
        if (error)
            *error = MSCMakeNotLoadedError();
        return nil;
    }

#if MSC_USE_REAL_BINDING
    try {
        return MSCNSStringFromJSON(_nativeDevice->GetRtpCapabilities());
    }
    catch (const std::exception &exception) {
        if (error)
            *error = MSCErrorFromException(exception);
        return nil;
    }
#else
    return self.routerRtpCapabilitiesJson ?: @"{}";
#endif
}

- (nullable NSString *)sctpCapabilitiesJsonWithError:(NSError **)error
{
    if (!self.loaded) {
        if (error)
            *error = MSCMakeNotLoadedError();
        return nil;
    }

#if MSC_USE_REAL_BINDING
    try {
        return MSCNSStringFromJSON(_nativeDevice->GetSctpCapabilities());
    }
    catch (const std::exception &exception) {
        if (error)
            *error = MSCErrorFromException(exception);
        return nil;
    }
#else
    return @"{}";
#endif
}

- (BOOL)canProduceKind:(NSString *)kind error:(NSError **)error
{
    if (![self validateCanProduceKind:kind error:error])
        return NO;

    return [self canProduceValueForKind:kind];
}

- (BOOL)validateCanProduceKind:(NSString *)kind error:(NSError **)error
{
    if (!self.loaded) {
        if (error)
            *error = MSCMakeNotLoadedError();
        return NO;
    }

    NSString *normalizedKind = [[kind ?: @"" lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![normalizedKind isEqualToString:@"audio"] && ![normalizedKind isEqualToString:@"video"]) {
        if (error)
            *error = MSCMakeInvalidStateError(@"kind must be 'audio' or 'video'.");
        return NO;
    }

    return YES;
}

- (BOOL)canProduceValueForKind:(NSString *)kind
{
    NSString *normalizedKind = [[kind ?: @"" lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

#if MSC_USE_REAL_BINDING
    try {
        return _nativeDevice->CanProduce(MSCStdStringFromNSString(normalizedKind));
    }
    catch (const std::exception &) {
        return NO;
    }
#else
    return YES;
#endif
}

- (MSCSendTransportHandle *)createSendTransportWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration error:(NSError **)error
{
    if (!self.loaded) {
        if (error)
            *error = MSCMakeInvalidStateError(@"The mediasoup device is not loaded yet.");
        return nil;
    }

#if MSC_USE_REAL_BINDING
    try {
        auto iceParameters = MSCParseJSONString(configuration.iceParametersJson, @"iceParametersJson");
        auto iceCandidates = MSCParseJSONString(configuration.iceCandidatesJson, @"iceCandidatesJson");
        auto dtlsParameters = MSCParseJSONString(configuration.dtlsParametersJson, @"dtlsParametersJson");
        auto appData = MSCParseOptionalJSONObject(configuration.appDataJson);
        auto options = MSCMakePeerConnectionOptions(_peerConnectionFactory);

        mediasoupclient::SendTransport *nativeTransport = nullptr;
        if (configuration.sctpParametersJson != nil) {
            auto sctpParameters = MSCParseJSONString(configuration.sctpParametersJson, @"sctpParametersJson");
            auto *listener = new MSCNativeSendTransportListener(nil);
            nativeTransport = _nativeDevice->CreateSendTransport(
              listener,
              MSCStdStringFromNSString(configuration.identifier),
              iceParameters,
              iceCandidates,
              dtlsParameters,
              sctpParameters,
              &options,
              appData);

            MSCSendTransportHandle *handle = [[MSCSendTransportHandle alloc] initWithConfiguration:configuration nativeTransport:nativeTransport peerConnectionFactory:_peerConnectionFactory];
            listener->SetOwner(handle);
            [handle setNativeListener:listener];
            return handle;
        }

        auto *listener = new MSCNativeSendTransportListener(nil);
        nativeTransport = _nativeDevice->CreateSendTransport(
          listener,
          MSCStdStringFromNSString(configuration.identifier),
          iceParameters,
          iceCandidates,
          dtlsParameters,
          &options,
          appData);

        MSCSendTransportHandle *handle = [[MSCSendTransportHandle alloc] initWithConfiguration:configuration nativeTransport:nativeTransport peerConnectionFactory:_peerConnectionFactory];
    listener->SetOwner(handle);
    [handle setNativeListener:listener];
        return handle;
    }
    catch (const std::exception &exception) {
        if (error)
            *error = MSCErrorFromException(exception);
        return nil;
    }
#else
    return [[MSCSendTransportHandle alloc] initWithConfiguration:configuration];
#endif
}

- (MSCRecvTransportHandle *)createRecvTransportWithConfiguration:(MSCMediasoupTransportConfiguration *)configuration error:(NSError **)error
{
    if (!self.loaded) {
        if (error)
            *error = MSCMakeInvalidStateError(@"The mediasoup device is not loaded yet.");
        return nil;
    }

#if MSC_USE_REAL_BINDING
    try {
        auto iceParameters = MSCParseJSONString(configuration.iceParametersJson, @"iceParametersJson");
        auto iceCandidates = MSCParseJSONString(configuration.iceCandidatesJson, @"iceCandidatesJson");
        auto dtlsParameters = MSCParseJSONString(configuration.dtlsParametersJson, @"dtlsParametersJson");
        auto appData = MSCParseOptionalJSONObject(configuration.appDataJson);
        auto options = MSCMakePeerConnectionOptions(_peerConnectionFactory);

        mediasoupclient::RecvTransport *nativeTransport = nullptr;
        if (configuration.sctpParametersJson != nil) {
            auto sctpParameters = MSCParseJSONString(configuration.sctpParametersJson, @"sctpParametersJson");
            auto *listener = new MSCNativeRecvTransportListener(nil);
            nativeTransport = _nativeDevice->CreateRecvTransport(
              listener,
              MSCStdStringFromNSString(configuration.identifier),
              iceParameters,
              iceCandidates,
              dtlsParameters,
              sctpParameters,
              &options,
              appData);

            MSCRecvTransportHandle *handle = [[MSCRecvTransportHandle alloc] initWithConfiguration:configuration nativeTransport:nativeTransport peerConnectionFactory:_peerConnectionFactory];
            listener->SetOwner(handle);
            [handle setNativeListener:listener];
            return handle;
        }

        auto *listener = new MSCNativeRecvTransportListener(nil);
        nativeTransport = _nativeDevice->CreateRecvTransport(
          listener,
          MSCStdStringFromNSString(configuration.identifier),
          iceParameters,
          iceCandidates,
          dtlsParameters,
          &options,
          appData);

        MSCRecvTransportHandle *handle = [[MSCRecvTransportHandle alloc] initWithConfiguration:configuration nativeTransport:nativeTransport peerConnectionFactory:_peerConnectionFactory];
    listener->SetOwner(handle);
    [handle setNativeListener:listener];
        return handle;
    }
    catch (const std::exception &exception) {
        if (error)
            *error = MSCErrorFromException(exception);
        return nil;
    }
#else
    return [[MSCRecvTransportHandle alloc] initWithConfiguration:configuration];
#endif
}

@end
