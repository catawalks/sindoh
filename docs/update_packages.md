# Unpacking a Sindoh update package

Cipher, key and commands per firmware line, and nothing else. This page
is kept free of what is *in* the packages, so that it can be handed to
someone who must work from a package alone
(sindoh-klipper `docs/model_intake.md`). Model facts are in
[other_models.md](other_models.md) and the model pages.

## Cipher and key per line

| USB folder | Line | Cipher | Key |
|---|---|---|---|
| `_update_rodin` | DP200 family | des3 | `sindoh024601779` |
| `_update_rodin_up` | 3DWOX 1 | AES | `sindoh024601779U` |
| `_update_rodin_prime` | 2X | des3 | `sindoh024601779` |
| `_update_rodin_1x` | 1X | AES | `sindoh0246017791` |
| `_update_rodin_h` | 7X | AES | `sindoh024601779H` |
| `_update_rodin_stf` | 30X | AES | unknown |

The 30X's key cannot be guessed from the others; it takes a real 30X's
`/app/crypto_key.dat` (other_models.md).

## Commands

- **des3:** `openssl des3 -d -salt -md md5 -k KEY -in FILE -out FILE.dec`
- **AES:** AES-256-CBC with the key's bytes as the IV and, padded with
  zeros to 32 bytes, as the key:

  ```
  K=$(printf 'KEY' | xxd -p)
  openssl aes-256-cbc -d -K ${K}00000000000000000000000000000000 -iv $K -in FILE -out FILE.dec
  ```

- The same for `update.she` and each `image.*` file that is encrypted.
  `update.she` decrypts to a bzip2 tar (`bzip2 -dc`).
- The images are nested: a tar that holds a `.tar.bz2`.
- **Check:** `/app/crypto_key.dat` inside the decrypted app archive is
  an openssl blob with an empty password
  (`openssl des3 -d -k "" -md md5` or
  `openssl aes-256-cbc -d -salt -k "" -md md5`, then `tar -xjO`); it
  unpacks to the key. It is inside the encrypted archive, so it
  confirms a key and does not give one.
- On Windows, `tar` cannot unpack the archives as they are (links,
  device nodes, file names with `:`): unpack regular files only and
  keep a list of everything with link targets.
- Read the scripts as text. Never run one: `snapshot_version.sh`
  writes the U-Boot environment.
