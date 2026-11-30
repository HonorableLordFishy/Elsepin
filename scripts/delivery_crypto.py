import base64, json, os, sys, zlib
from pathlib import Path
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

def seal(value, public, context):
    key, nonce = os.urandom(32), os.urandom(12)
    encrypted_key = public.encrypt(key, padding.OAEP(mgf=padding.MGF1(hashes.SHA256()), algorithm=hashes.SHA256(), label=context.encode()))
    data = AESGCM(key).encrypt(nonce, zlib.compress(json.dumps(value).encode()), context.encode())
    return {k:base64.b64encode(v).decode() for k,v in [('key',encrypted_key),('nonce',nonce),('data',data)]}

def unseal(value, private, context):
    key = private.decrypt(base64.b64decode(value['key']), padding.OAEP(mgf=padding.MGF1(hashes.SHA256()), algorithm=hashes.SHA256(), label=context.encode()))
    data = AESGCM(key).decrypt(base64.b64decode(value['nonce']),base64.b64decode(value['data']),context.encode())
    return json.loads(zlib.decompress(data))

if __name__ == '__main__':
    mode, keypath, infile, outfile, *rest = sys.argv[1:]
    if mode == 'keygen':
        private = rsa.generate_private_key(public_exponent=65537,key_size=3072)
        Path(keypath).write_bytes(private.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption()))
        os.chmod(keypath,0o600)
        Path(outfile).write_bytes(private.public_key().public_bytes(serialization.Encoding.PEM,serialization.PublicFormat.SubjectPublicKeyInfo))
    else:
        value=json.loads(Path(infile).read_text())
        keybytes=Path(keypath).read_bytes()
        if mode=='seal':
            result=seal(value,serialization.load_pem_public_key(keybytes),rest[0])
        else:
            result=unseal(value,serialization.load_pem_private_key(keybytes,password=None),rest[0])
        Path(outfile).write_text(json.dumps(result))
        os.chmod(outfile,0o600)
