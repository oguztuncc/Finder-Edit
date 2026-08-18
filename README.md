# Büyük Liste

macOS 14 için büyük, ayarlanabilir küçük resimli liste görünümü sunan odaklı bir dosya tarayıcısıdır. MKV, WebM, AVI ve FLV dosyaları için Finder Quick Look önizleme ve thumbnail uzantıları içerir.

## Derleme

Gereksinimler: Apple Silicon Mac, macOS 14, Xcode 15.3, CMake 3.29+ ve internet bağlantısı.

```sh
./scripts/fetch-vlc.sh
./scripts/build.sh
```

Derlenen uygulama `dist/BuyukListe.app` altında oluşur. Kişisel kurulum için:

```sh
./scripts/install.sh
```

Finder uzantısı otomatik etkinleşmezse **Sistem Ayarları → Gizlilik ve Güvenlik → Uzantılar → Quick Look** bölümünden Büyük Liste uzantılarını etkinleştirin.

## Kullanım

- Görsel boyutunu sağ alttaki kaydırıcıdan 32–192 px arasında değiştirin.
- Bir video seçip `Boşluk` tuşuna basarak yerleşik oynatıcıyı açın.
- Diğer desteklenen dosyalarda `Boşluk`, macOS Quick Look panelini açar.
- Klasöre girmek veya dosyayı varsayılan uygulamayla açmak için çift tıklayın.

## Lisans

Uygulama libVLC kullanır. libVLC, LGPL 2.1 veya sonrası koşullarıyla sunulur. Derleme sırasında alınan VideoLAN lisans bildirimleri uygulama bağımlılıklarıyla birlikte korunur.

