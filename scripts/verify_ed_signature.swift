// Verifies a Sparkle EdDSA signature over a file with a public key, both base64 as
// Sparkle writes them. Exits 0 when the signature is valid, 1 when it is not, 2 on bad input.
//
// Usage: swift scripts/verify_ed_signature.swift <public-key> <signature> <file>
import CryptoKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 4,
      let keyData = Data(base64Encoded: arguments[1]),
      let signature = Data(base64Encoded: arguments[2]),
      let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
      let contents = FileManager.default.contents(atPath: arguments[3])
else {
    FileHandle.standardError.write(Data("usage: verify_ed_signature.swift <public-key> <signature> <file>\n".utf8))
    exit(2)
}
exit(publicKey.isValidSignature(signature, for: contents) ? 0 : 1)
