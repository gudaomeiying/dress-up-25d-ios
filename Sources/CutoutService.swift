import UIKit
import Vision
import CoreImage

/// 本机抠图：照片不离开设备。
enum CutoutService {
    private static let context = CIContext()

    /// 人物分割，保留真人形象与五官。
    static func personCutout(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do {
            try handler.perform([request])
            guard let mask = request.results?.first?.pixelBuffer else { return image }
            return applyMask(to: image, maskBuffer: mask) ?? image
        } catch {
            return image
        }
    }

    /// 服装前景抠图（iOS 17+ 前景实例分割），失败时返回原图由用户手动调整。
    static func clothingCutout(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do {
            try handler.perform([request])
            guard let result = request.results?.first else { return image }
            let buffer = try result.generateMaskedImage(
                ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: true)
            let ci = CIImage(cvPixelBuffer: buffer)
            guard let out = context.createCGImage(ci, from: ci.extent) else { return image }
            return UIImage(cgImage: out, scale: image.scale, orientation: .up)
        } catch {
            return image
        }
    }

    private static func applyMask(to image: UIImage, maskBuffer: CVPixelBuffer) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let foreground = CIImage(cgImage: cg)
        var mask = CIImage(cvPixelBuffer: maskBuffer)
        // 分割掩码尺寸可能与原图不同，缩放到原图大小
        let sx = foreground.extent.width / mask.extent.width
        let sy = foreground.extent.height / mask.extent.height
        mask = mask.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
        let transparent = CIImage(color: .clear).cropped(to: foreground.extent)
        guard let filter = CIFilter(name: "CIBlendWithMask") else { return nil }
        filter.setValue(foreground, forKey: kCIInputImageKey)
        filter.setValue(transparent, forKey: kCIInputBackgroundImageKey)
        filter.setValue(mask, forKey: kCIInputMaskImageKey)
        guard let output = filter.outputImage,
              let out = context.createCGImage(output, from: foreground.extent)
        else { return nil }
        return UIImage(cgImage: out, scale: image.scale, orientation: .up)
    }
}
