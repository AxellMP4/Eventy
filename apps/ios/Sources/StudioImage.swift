import SwiftUI
import CoreImage
import Vision

enum StudioImage {
    static func prepare(_ data:Data, cut:Bool) throws ->String {
        guard data.count<=16_000_000,let source=CGImageSourceCreateWithData(data as CFData,nil),
              let image=CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:960] as CFDictionary)
        else{throw Failure("Photo non prise en charge.")}
        var input=CIImage(cgImage:image)
        if cut {
            let handler=VNImageRequestHandler(cgImage:image)
            let request=VNGenerateForegroundInstanceMaskRequest()
            try handler.perform([request])
            guard let result=request.results?.first else{throw Failure("Sujet non détecté.")}
            let buffer=try result.generateMaskedImage(ofInstances:result.allInstances,from:handler,croppedToInstancesExtent:true)
            input=CIImage(cvPixelBuffer:buffer)
        }
        let context=CIContext()
        for edge in [420,300,215,156,112,80] {
            let scale=min(1,CGFloat(edge)/max(input.extent.width,input.extent.height))
            let layer=input.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
            if let png=context.pngRepresentation(of:layer,format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB()),png.count<=39000 {return png.base64EncodedString()}
        }
        throw Failure("Image trop détaillée.")
    }
}

struct StudioGuides:View {
    let layer:PulseLayer
    var body:some View {
        ZStack {
            if layer.x==0.5 { Rectangle().fill(.white.opacity(0.65)).frame(width:1) }
            if layer.y==0.5 { Rectangle().fill(.white.opacity(0.65)).frame(height:1) }
        }.allowsHitTesting(false)
    }
}
