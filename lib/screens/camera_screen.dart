import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart'; // YENİ: Konum için
import 'package:geocoding/geocoding.dart';   // YENİ: Adres için
// ignore: unused_import
import 'dart:io';

/// GLOBAL KAMERA LİSTESİ
List<CameraDescription> cameras = [];

class CameraScreen extends StatefulWidget {
  final VoidCallback? onSwitchToAudioBook;

  const CameraScreen({super.key, this.onSwitchToAudioBook});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  // --- ARAÇLAR ---
  CameraController? _controller;
  final FlutterTts flutterTts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool isAnalyzing = false;
  bool isListening = false;
  String statusText = "Komut için Basılı Tutun";

  @override
  void initState() {
    super.initState();
    _initSystem();
  }

  Future<void> _initSystem() async {
    // 1. İzinler (Konum iznini de ekledik)
    await [
      Permission.camera, 
      Permission.microphone, 
      Permission.location // YENİ: Konum izni istiyoruz
    ].request();

    // 2. Kameraları Bul
    try {
      if (cameras.isEmpty) {
        cameras = await availableCameras();
      }
    } catch (e) {
      print("Kamera listesi alınamadı: $e");
    }

    // 3. TTS Ayarları
    await flutterTts.setLanguage("tr-TR");
    await flutterTts.setSpeechRate(0.5);

    // 4. Kamera Başlatma
    if (cameras.isNotEmpty) {
      _controller = CameraController(
        cameras[0],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      
      try {
        await _controller!.initialize();
        if (mounted) setState(() {});
      } catch (e) {
        print("Kamera başlatma hatası: $e");
      }

      Future.delayed(const Duration(seconds: 1), () {
        speak(
          "Asistan hazır. 'Parayı tanı', 'Yazıyı oku' veya 'Neredeyim' diyebilirsiniz.",
        );
      });
    }
  }

  Future<void> speak(String text) async {
    await flutterTts.stop();
    if (text.isNotEmpty) {
      await flutterTts.speak(text);
    }
  }

  // --- SES DİNLEME ---
  void _startListening() async {
    if (isAnalyzing) return;

    bool available = await _speech.initialize(
      onError: (val) => print("Hata: $val"),
      onStatus: (val) => print("Durum: $val"),
    );

    if (available) {
      setState(() {
        isListening = true;
        statusText = "Dinliyorum...";
      });

      HapticFeedback.mediumImpact();
      speak("Dinliyorum...");

      _speech.listen(
        localeId: "tr_TR",
        onResult: (val) {
          if (val.hasConfidenceRating && val.confidence > 0) {
            String command = val.recognizedWords.toLowerCase();
            print("Algılanan komut: $command"); // Konsola yazdıralım

            // --- KOMUT AYRIŞTIRMA ---
            if (command.contains("para")) {
              _processCommand("para");
            } 
            else if (command.contains("kitap") || command.contains("sesli")) {
              _processCommand("kitap");
            }
            // YENİ: Konum komutları
            else if (command.contains("nerede") || command.contains("konum") || command.contains("adres")) {
               _processCommand("konum");
            }
            else if (command.contains("oku") || command.contains("yazı")) {
              _processCommand("oku");
            } 
            else if (command.contains("ne") || command.contains("kim")) {
              _processCommand("ne");
            }
          }
        },
      );
    } else {
      speak("Mikrofon hatası.");
    }
  }

  void _stopListening() {
    _speech.stop();
    if (mounted) {
      setState(() {
        isListening = false;
        statusText = "Komut için Basılı Tutun";
      });
    }
  }

  // --- KOMUT İŞLE ---
  void _processCommand(String type) {
    _speech.stop();
    setState(() => isListening = false);

    // 1. Kitap Modu Kontrolü
    if (type.contains("kitap")) {
      speak("Sesli kitap moduna geçiliyor.");
      widget.onSwitchToAudioBook?.call();
      return; 
    }

    // 2. Konum Modu Kontrolü (YENİ)
    if (type == "konum") {
      _getLocationAndSpeak();
      return; // Kamerayı çalıştırmaya gerek yok, o yüzden return diyoruz.
    }

    // 3. Kamera Modları
    String prompt = "";
    if (type == "para") {
      speak("Para modu. Çekiyorum.");
      prompt =
          "Bu resimdeki paranın türü ve miktarı nedir? Sadece net miktarı söyle hızlı ve kısa cümle olacak şekilde.";
    } else if (type == "oku") {
      speak("Okuma modu. Çekiyorum.");
      prompt = "Bu resimdeki metinleri satır satır oku. Yorum yapma.";
    } else {
      speak("Tanıma modu. Çekiyorum.");
      prompt =
          "Bu fotoğrafta ne var? Görme engelli birine anlatır gibi özetle hızlı ve kısa olsun.";
    }

    _takePictureAndAnalyze(prompt);
  }

  // --- YENİ: KONUM BULMA FONKSİYONU ---
  Future<void> _getLocationAndSpeak() async {
    setState(() {
      statusText = "Konum Bulunuyor...";
    });
    speak("Konumunuzu buluyorum, lütfen bekleyin.");

    try {
      // Servis açık mı?
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        speak("Konum servisi kapalı. Lütfen GPS'i açın.");
        return;
      }

      // İzin var mı?
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          speak("Konum izni verilmedi.");
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high, // Önce yüksek dene
        timeLimit: const Duration(seconds: 15), 
      ).catchError((e) async {
        // Eğer yüksek hassasiyet hata verirse, düşük hassasiyet (Low) ile tekrar dene
        print("Yüksek hassasiyet başarısız, düşük deneniyor...");
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 15),
        );
      });

      // ... buraya kadar olan kısım aynı ...

      // 4. Adrese Çevir (GÜNCELLENMİŞ DETAYLI VERSİYON)
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude, 
        position.longitude
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        String address = "";
        
        // Android'de 'street' alanı genelde tam adresi verir, önce onu deneyelim.
        if (place.street != null && place.street!.length > 5) {
           address = place.street!;
        } 
        else {
           // Eğer hazır adres yoksa parçaları biz birleştirelim
           if (place.thoroughfare != null && place.thoroughfare!.isNotEmpty) {
             address += "${place.thoroughfare}, "; // Cadde/Sokak
           }
           if (place.subThoroughfare != null && place.subThoroughfare!.isNotEmpty) {
             address += "No: ${place.subThoroughfare}, "; // Kapı No
           }
           if (place.name != null && place.name != place.street && place.name != place.thoroughfare) {
             address += "${place.name}, "; // Bina Adı / İşyeri Adı
           }
           if (place.subLocality != null && place.subLocality!.isNotEmpty) {
             address += "${place.subLocality} Mahallesi, "; // Mahalle
           }
           if (place.subAdministrativeArea != null && place.subAdministrativeArea!.isNotEmpty) {
             address += "${place.subAdministrativeArea}, "; // İlçe (Örn: Merkez)
           }
           if (place.administrativeArea != null) {
             address += place.administrativeArea!; // İl (Örn: Kastamonu)
           }
        }

        print("DETAYLI ADRES: $address"); // Konsolda görelim
        
        // Bazen adres çok uzun olabilir, kullanıcıyı sıkmamak için gereksiz tekrarları temizleyelim
        // Örn: "Kuzeykent, Kuzeykent" gibi tekrarları önler.
        
        speak("Şu anda buradasınız: $address");
        
        setState(() {
           statusText = address; 
        });

      } else {
        speak("Konum koordinatları alındı ancak adres ismine çevrilemedi.");
      }
      
      // ... catch ve finally kısımları aynı kalsın ...

    } catch (e) {
      print("Konum Hatası: $e");
      speak("Konum alınırken bir hata oluştu.");
    } finally {
      if(mounted) {
        setState(() {
          statusText = "Komut için Basılı Tutun";
        });
      }
    }
  }

  // --- FOTOĞRAF + GEMINI ---
  Future<void> _takePictureAndAnalyze(String promptText) async {
    if (_controller == null || !_controller!.value.isInitialized) {
      speak("Kamera bağlantısı koptu.");
      return;
    }

    if (isAnalyzing) {
      setState(() => isAnalyzing = false);
    }

    setState(() {
      isAnalyzing = true;
      statusText = "Çekiliyor...";
    });

    try {
      await flutterTts.stop();

      XFile image;
      await _controller!.setFlashMode(FlashMode.off);
      image = await _controller!.takePicture();

      await _controller!.pausePreview();
      await _controller!.resumePreview();

      HapticFeedback.heavyImpact();
      speak("Analiz ediliyor...");
      setState(() => statusText = "Analiz Ediliyor...");

      // DİKKAT: Kendi API Key'inizi buraya yazmayı unutmayın
      final apiKey = '';
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
      );

      final imageBytes = await image.readAsBytes();

      final response = await model.generateContent([
        Content.multi([
          TextPart(promptText),
          DataPart('image/jpeg', imageBytes),
        ])
      ]);

      if (response.text != null) {
        await speak(response.text!);
      } else {
        speak("Görüntü net değil.");
      }
    } catch (e) {
      print("GENEL HATA: $e");
      speak("Bağlantı sorunu oluştu.");
    } finally {
      if (mounted) {
        setState(() {
          isAnalyzing = false;
          statusText = "Komut için Basılı Tutun";
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          // 1. KAMERA GÖRÜNTÜSÜ
          SizedBox.expand(
            child: CameraPreview(_controller!),
          ),
          
          // 2. DOKUNMATİK ALAN VE YAZI
          Positioned.fill(
            child: GestureDetector(
              onLongPressStart: (_) => _startListening(),
              onLongPressEnd: (_) {
                if (isListening) _stopListening();
              },
              onTap: isAnalyzing ? null : () => _processCommand("ne"),
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: isAnalyzing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            statusText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}