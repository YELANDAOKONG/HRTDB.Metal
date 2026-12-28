// Independent peer for the optional macOS integration test. Only public keys,
// encapsulations, signatures and authenticated synthetic data cross the pipes.
using HRTDB.Cryptography.Algorithms;
using HRTDB.Cryptography.Keys.Exchanges;
using HRTDB.Cryptography.Keys.Signatures;
using HRTDB.Data;
using HRTDB.Data.Enums;
using HRTDB.Data.Models;
using Org.BouncyCastle.Crypto;

static byte[] Receive() => Convert.FromBase64String(Console.ReadLine() ?? throw new EndOfStreamException());
static void Send(byte[] data) => Console.WriteLine(Convert.ToBase64String(data));
var domain = "test-domain"u8.ToArray();
var message = "message"u8.ToArray();
var sender = new HybridExchange(domain);
((IKemEncapsulator)sender).Init(HybridExchangeKeyParameters.FromPublicKey(Receive()));
var packet = new byte[HybridExchange.EncapsulationLength];
var key = new byte[HybridExchange.SharedKeyLength];
sender.Encapsulate(packet, key);
Send(packet);
Send(LayeredEncryption.Encrypt(key, message, domain));
var pair = new HybridExchangeKeyGenerator().GenerateKeyPair();
Send(((HybridExchangeKeyParameters)pair.Public).ExportPublicKey());
var receiver = new HybridExchange(domain);
((IKemDecapsulator)receiver).Init(pair.Private);
receiver.Decapsulate(Receive(), key);
if (!LayeredEncryption.Decrypt(key, Receive(), domain).SequenceEqual(message)) throw new InvalidDataException();
if (!HybridSignature.Verify(Receive(), message, Receive(), domain)) throw new InvalidDataException();
var signing = new HybridSignatureKeyGenerator().GenerateKeyPair();
var signer = new HybridSignature(domain);
signer.Init(true, signing.Private);
signer.BlockUpdate(message);
Send(((HybridSignatureKeyParameters)signing.Public).ExportPublicKey());
Send(signer.GenerateSignature());
foreach(var format in new[]{ DataFormat.Json, DataFormat.Yaml, DataFormat.Bson }) {
    var credentials = DataEncryptionCredentials.FromPassword("test-only-密码");
    var snapshot = HrtDbData.Import(Receive(),format,credentials);
    Send(HrtDbData.Export(snapshot,format,credentials));
}
