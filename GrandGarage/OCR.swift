import Foundation
import UIKit
import Vision

struct OCRResult {
    var total: Double? = nil
    var quantity: Double? = nil
    var pricePerUnit: Double? = nil
    var odometer: Double? = nil
    var rawText = ""
}

/// On-device receipt / pump / odometer OCR with Vision.
/// Extracted values are always shown for user confirmation first.
enum ReceiptOCR {
    static func recognize(_ image: UIImage) async -> OCRResult {
        guard let cg = image.cgImage else { return OCRResult() }
        let text: String = await withCheckedContinuation { cont in
            let request = VNRecognizeTextRequest { req, _ in
                let lines = (req.results as? [VNRecognizedTextObservation] ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                cont.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US", "ar-SA"]
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do { try handler.perform([request]) }
                catch { cont.resume(returning: "") }
            }
        }
        return parse(text)
    }

    /// Heuristic parse: numbers near total/litre/price/odometer keywords
    /// (English + Arabic). Falls back to the largest plausible amount.
    static func parse(_ text: String) -> OCRResult {
        var result = OCRResult()
        result.rawText = text
        let normalized = text
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "٫", with: ".")
        let lines = normalized.split(separator: "\n").map(String.init)
        func numbers(in line: String) -> [Double] {
            line.split(whereSeparator: { !$0.isNumber && $0 != "." })
                .compactMap { Double($0) }
                .filter { $0 > 0 }
        }
        for line in lines {
            let lower = line.lowercased()
            let nums = numbers(in: line)
            guard let value = nums.max() else { continue }
            if lower.contains("total") || lower.contains("amount") || line.contains("المجموع")
                || line.contains("الإجمالي") || line.contains("المبلغ") {
                result.total = value
            } else if lower.contains("litre") || lower.contains("liter")
                || lower.contains("gallon") || line.contains("لتر") || line.contains("الكمية") {
                result.quantity = value
            } else if lower.contains("/l") || lower.contains("per litre")
                || lower.contains("price") || line.contains("سعر اللتر") || line.contains("السعر") {
                result.pricePerUnit = nums.min()
            } else if lower.contains("odometer") || lower.contains("mileage")
                || line.contains("العداد") || line.contains("الممشى") {
                result.odometer = value
            }
        }
        if result.total == nil {
            let all = lines.flatMap { numbers(in: $0) }.filter { $0 < 100000 }
            result.total = all.max()
        }
        if result.pricePerUnit == nil, let total = result.total,
           let qty = result.quantity, qty > 0 {
            result.pricePerUnit = total / qty
        }
        return result
    }
}
