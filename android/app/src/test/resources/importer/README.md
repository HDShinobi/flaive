Archives made by other programs, to check decryption against something we did not write.

- `rar5-psw.rar`, `rar5-hpsw.rar`: made with WinRAR, from the tests of python-rarfile
  (https://github.com/markokr/rarfile, ISC license, Copyright Marko Kreen). Password: `password`.
- `zip-*.zip`: made with macOS `bsdtar` and `zip`; the songs are the bytes 0, 1, 2 ... repeating.
  Password: `mật khẩu`.
- `zip-legacy-crc-deflate.zip`: the same song, but its password is checked against the checksum instead of
  the time, which those two never write. Made with a script; Python `zipfile` and `unzip` open it.
