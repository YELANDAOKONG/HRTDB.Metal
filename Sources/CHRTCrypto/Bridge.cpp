#include "CHRTCrypto.h"
#include "botan_all.h"
#include <algorithm>

using namespace Botan;
using Byte = uint8_t;
using Bytes = std::span<const Byte>;

// No exception or private key representation crosses the C ABI.
bool hrt_argon(const Byte* password, size_t count, const Byte* salt, size_t size, Byte* output, size_t length) {
    try {
        Argon2(2, 65536, 3, 4).derive_key(output, length, count ? reinterpret_cast<const char*>(password) : "", count, salt, size);
        return true;
    } catch (...) { return false; }
}

bool hrt_argon_import(const Byte* password, size_t count, const Byte* salt, size_t size,
                      Byte* output, size_t memory, size_t iterations, size_t lanes) {
    try {
        Argon2(2, memory, iterations, lanes).derive_key(output, 32,
            count ? reinterpret_cast<const char*>(password) : "", count, salt, size);
        return true;
    } catch (...) { return false; }
}

bool hrt_cipher(int mode, bool encrypt, const Byte* key, const Byte* nonce, const Byte* aad, size_t aadSize,
                const Byte* input, size_t size, Byte* output, size_t length) {
    try {
        const auto dir = encrypt ? Cipher_Dir::Encryption : Cipher_Dir::Decryption;
        std::unique_ptr<Cipher_Mode> cipher;
        if(mode == 0) {
            auto eax = AEAD_Mode::create_or_throw("Twofish/EAX", dir);
            eax->set_key(key, 32);
            eax->set_associated_data(aad, aadSize);
            cipher = std::move(eax);
        } else {
            cipher = Cipher_Mode::create_or_throw(mode == 1 ? "AES-256/XTS" : "Twofish/XTS", dir);
            cipher->set_key(key, 64);
        }
        cipher->start(nonce, 16);
        secure_vector<Byte> block(size);
        if(size) std::copy_n(input, size, block.begin());
        cipher->finish(block);
        if(block.size() != length) return false;
        if(length) std::copy(block.begin(), block.end(), output);
        return true;
    } catch (...) { return false; }
}

struct HRTKey {
    std::unique_ptr<DH_PrivateKey> dh;
    std::unique_ptr<RSA_PrivateKey> rsa;
    std::unique_ptr<Dilithium_PrivateKey> ml;
};

static const DL_Group& group3072() {
    static const DL_Group group("ffdhe/ietf/3072");
    return group;
}

HRTKey* hrt_generate(bool signing, Byte* output) {
    try {
        auto key = std::make_unique<HRTKey>();
        auto& rng = system_rng();
        if(signing) {
            key->rsa = std::make_unique<RSA_PrivateKey>(rng, 3072);
            key->rsa->get_n().serialize_to({output, 384});
            key->ml = std::make_unique<Dilithium_PrivateKey>(rng, DilithiumMode::ML_DSA_6x5);
            auto raw = key->ml->raw_public_key_bits();
            if(raw.size() != 1952) return nullptr;
            std::copy(raw.begin(), raw.end(), output + 384);
        } else {
            key->dh = std::make_unique<DH_PrivateKey>(rng, group3072());
            auto raw = key->dh->public_value();
            if(raw.size() != 384) return nullptr;
            std::copy(raw.begin(), raw.end(), output);
        }
        return key.release();
    } catch (...) { return nullptr; }
}
void hrt_destroy(HRTKey* key) { delete key; }

bool hrt_valid_dh(const Byte* bytes) {
    try { return group3072().verify_public_element(BigInt::from_bytes({bytes,384})); }
    catch (...) { return false; }
}

bool hrt_agree(HRTKey* key, const Byte* peer, Byte* output) {
    try {
        if(!key->dh || !hrt_valid_dh(peer)) return false;
        PK_Key_Agreement agreement(*key->dh, system_rng(), "Raw");
        auto secret = agreement.derive_key(0, Bytes(peer,384));
        if(secret.size() != 384) return false;
        std::copy(secret.begin(), secret.end(), output);
        return true;
    } catch (...) { return false; }
}

static constexpr auto pss = "PSS(SHA-512,MGF1,64)";
// FIPS 204 HashML-DSA with empty context. The private Botan build
// supplies 01 00, followed by the DER SHA-512 OID and the 64-byte digest.
static auto prehash(const Byte* digest) {
    std::array<Byte,75> input{0x06,0x09,0x60,0x86,0x48,0x01,0x65,0x03,0x04,0x02,0x03};
    std::copy_n(digest,64,input.begin()+11);
    return input;
}

bool hrt_sign(HRTKey* key, const Byte* msg, size_t n, const Byte* digest, Byte* output) {
    try {
        if(!key->rsa || !key->ml) return false;
        auto& rng = system_rng();
        auto rsa = PK_Signer(*key->rsa,rng,pss).sign_message({msg,n},rng);
        auto ml = PK_Signer(*key->ml,rng,"Randomized").sign_message(prehash(digest),rng);
        if(rsa.size()!=384 || ml.size()!=3309) return false;
        std::copy(rsa.begin(),rsa.end(),output);
        std::copy(ml.begin(),ml.end(),output+384);
        return true;
    } catch (...) { return false; }
}

bool hrt_valid_signer(const Byte* pub) {
    try {
        auto n = BigInt::from_bytes({pub,384});
        if(n.bits()!=3072 || !n.is_odd()) return false;
        Dilithium_PublicKey ml({pub+384,1952},DilithiumMode::ML_DSA_6x5);
        return RSA_PublicKey(n,BigInt(65537)).check_key(system_rng(),false);
    } catch (...) { return false; }
}
bool hrt_verify(const Byte* pub, const Byte* msg, size_t n, const Byte* digest, const Byte* sig) {
    try {
        RSA_PublicKey rsa(BigInt::from_bytes({pub,384}),BigInt(65537));
        Dilithium_PublicKey ml({pub+384,1952},DilithiumMode::ML_DSA_6x5);
        return PK_Verifier(rsa,pss).verify_message({msg,n},{sig,384}) &&
            PK_Verifier(ml,"").verify_message(prehash(digest),{sig+384,3309});
    } catch (...) { return false; }
}
