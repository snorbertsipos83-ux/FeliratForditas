import AVFoundation
import CoreMedia
import VideoToolbox

/// H.264 (Annex B) képkockák dekódolása CVPixelBuffer-re a VideoToolbox-szal.
final class VideoDecoder {
    /// Minden dekódolt képnél (háttérszálon).
    var onImage: ((CVPixelBuffer, CMTime) -> Void)?

    private var format: CMVideoFormatDescription?
    private var session: VTDecompressionSession?
    private var sps = Data(), pps = Data()
    private var frameIndex: Int64 = 0
    private(set) var decodedCount = 0
    private(set) var errorCount = 0

    func decode(_ data: Data) {
        var units = [Data]()
        var newSPS: Data?, newPPS: Data?
        for nal in Self.splitAnnexB(data) {
            guard let first = nal.first else { continue }
            switch first & 0x1F {
            case 7: newSPS = nal
            case 8: newPPS = nal
            case 9, 6: break              // AUD, SEI – nem kell
            default: units.append(nal)
            }
        }
        if let s = newSPS, let p = newPPS, s != sps || p != pps {
            sps = s; pps = p
            makeSession()
        }
        guard let session, let format, !units.isEmpty else { return }

        var avcc = Data()
        for u in units {
            var len = UInt32(u.count).bigEndian
            withUnsafeBytes(of: &len) { avcc.append(contentsOf: $0) }
            avcc.append(u)
        }
        var block: CMBlockBuffer?
        let size = avcc.count
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: size,
                                                 blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
                                                 dataLength: size, flags: 0, blockBufferOut: &block) == noErr,
              let block else { return }
        avcc.withUnsafeBytes { raw in
            _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: size)
        }
        frameIndex += 1
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 30),
                                        presentationTimeStamp: CMTime(value: frameIndex, timescale: 30),
                                        decodeTimeStamp: .invalid)
        var sampleSize = size
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format,
                                        sampleCount: 1, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
                                        sampleSizeEntryCount: 1, sampleSizeArray: &sampleSize,
                                        sampleBufferOut: &sample) == noErr, let sample else { return }
        let pts = timing.presentationTimeStamp
        VTDecompressionSessionDecodeFrame(session, sampleBuffer: sample, flags: [._EnableAsynchronousDecompression],
                                          infoFlagsOut: nil) { [weak self] status, _, image, _, _ in
            guard let self else { return }
            if status == noErr, let image {
                self.decodedCount += 1
                self.onImage?(image, pts)
            } else {
                self.errorCount += 1
            }
        }
    }

    func reset() {
        if let session { VTDecompressionSessionInvalidate(session) }
        session = nil; format = nil; sps = Data(); pps = Data()
    }

    private func makeSession() {
        if let session { VTDecompressionSessionInvalidate(session) }
        session = nil
        var fmt: CMVideoFormatDescription?
        let status: OSStatus = sps.withUnsafeBytes { s in
            pps.withUnsafeBytes { p in
                let ptrs: [UnsafePointer<UInt8>] = [s.bindMemory(to: UInt8.self).baseAddress!,
                                                    p.bindMemory(to: UInt8.self).baseAddress!]
                let sizes = [sps.count, pps.count]
                return CMVideoFormatDescriptionCreateFromH264ParameterSets(
                    allocator: nil, parameterSetCount: 2, parameterSetPointers: ptrs,
                    parameterSetSizes: sizes, nalUnitHeaderLength: 4, formatDescriptionOut: &fmt)
            }
        }
        guard status == noErr, let fmt else { return }
        format = fmt
        let attrs: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary,
        ]
        var s: VTDecompressionSession?
        VTDecompressionSessionCreate(allocator: nil, formatDescription: fmt, decoderSpecification: nil,
                                     imageBufferAttributes: attrs as CFDictionary, outputCallback: nil,
                                     decompressionSessionOut: &s)
        session = s
    }

    /// Annex B bájtfolyam szétvágása NAL egységekre (start code-ok nélkül).
    static func splitAnnexB(_ d: Data) -> [Data] {
        var result = [Data]()
        let bytes = [UInt8](d)
        var i = 0, start = -1
        while i + 3 <= bytes.count {
            if bytes[i] == 0 && bytes[i + 1] == 0 && (bytes[i + 2] == 1 || (i + 3 < bytes.count && bytes[i + 2] == 0 && bytes[i + 3] == 1)) {
                let scLen = bytes[i + 2] == 1 ? 3 : 4
                if start >= 0 { result.append(Data(bytes[start..<i])) }
                i += scLen
                start = i
            } else {
                i += 1
            }
        }
        if start >= 0 && start < bytes.count { result.append(Data(bytes[start...])) }
        return result
    }
}
