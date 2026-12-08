# AddLib

Menambahkan folder library ke Search Path dan/atau Browsing Path IDE Embarcadero RAD Studio / Delphi.

## Cara pakai

1. Jalankan `Win64\Release\AddLib.exe`.
2. Pilih versi Delphi / RAD Studio yang terdeteksi di mesin ini.
3. Pilih folder akar library, misalnya `E:\delphi\komponen\OfficeXML4D-main`.
4. Atur filter folder (opsional: hanya folder yang berisi `.pas`, `.inc`, atau `.dcu`), lalu tekan **Pindai**.
5. Centang folder dan platform yang diinginkan (Win32, Win64, dan platform lain yang terpasang).
6. Pilih target **Search Path** dan/atau **Browsing Path**.
7. Tekan **Pratinjau**, periksa hasilnya, lalu **Cadangkan dan tulis**.

Nilai lama dicadangkan ke berkas `.reg` berstempel waktu di `%LOCALAPPDATA%\AddLib\cadangan` sebelum registry ditulis.

Jika `bds.exe` sedang berjalan, AddLib menampilkan peringatan. Tutup IDE secara manual bila perlu. AddLib tidak mematikan proses IDE.

Penulisan memakai `HKEY_CURRENT_USER` (pengaturan per pengguna), jadi tidak memerlukan hak Administrator.

## Uji otomatis (tanpa menulis ke kunci Delphi asli)

```
Win64\Release\AddLib.Uji.exe --uji uji-hasil.txt
```

`AddLib.exe --uji` juga menjalankan uji yang sama. Mode ini hanya memakai `HKCU\Software\AddLibTest` (bukan kunci Embarcadero), lalu menghapus kunci itu jika penulisan berhasil. Berkas cadangan contoh dan hasil uji ditulis di folder yang sama dengan berkas hasil.

## Catatan "Access denied" (integritas Low)

Folder `E:\proyek` memiliki label `Mandatory Label\Low Mandatory Level`. Exe yang dibuild di dalamnya mewarisi label itu dan berjalan dengan integritas Low, sehingga penulisan ke `HKCU` ditolak dengan kode 5 (Access is denied).

AddLib sekarang mendeteksi kondisi ini:

- Menampilkan peringatan di jendela utama.
- Tombol **Cadangkan dan tulis** tidak menulis registry, lalu menawarkan **Simpan rencana ke .reg**.
- Pesan galat menyebut penyebab dan solusinya.

Untuk menulis langsung, salin `Win64\Release\AddLib.exe` ke folder tanpa label Low (misalnya `%LOCALAPPDATA%\AddLib\`), lalu jalankan salinan itu. AddLib tidak mengubah label integritas `E:\proyek`.
