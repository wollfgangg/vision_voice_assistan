import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:read_pdf_text/read_pdf_text.dart'; // YENİ KÜTÜPHANE

class AudioBookScreen extends StatefulWidget {
  const AudioBookScreen({super.key});

  @override
  State<AudioBookScreen> createState() => _AudioBookScreenState();
}

class _AudioBookScreenState extends State<AudioBookScreen> {
  final FlutterTts flutterTts = FlutterTts();
  
  bool isPlaying = false;
  bool isLoading = false;
  String currentTitle = "Bir kitap veya PDF seçin";
  
  List<Map<String, String>> books = [
    {
      "title": "İstiklal Marşı",
      "content":
          "Korkma, sönmez bu şafaklarda yüzen al sancak; Sönmeden yurdumun üstünde tüten en son ocak. O benim milletimin yıldızıdır, parlayacak; O benimdir, o benim milletimindir ancak."
    },
    {
      "title": "Gençliğe Hitabe",
      "content":
          "Ey Türk gençliği! Birinci vazifen, Türk istiklâlini, Türk Cumhuriyetini, ilelebet, muhafaza ve müdafaa etmektir."
    },
  ];

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("tr-TR");
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setPitch(1.0);

    flutterTts.setCompletionHandler(() {
      setState(() {
        isPlaying = false;
        currentTitle = "Okuma bitti";
      });
    });
  }

  // --- YENİ PDF OKUMA FONKSİYONU ---
  Future<void> _pickPDF() async {
    await flutterTts.stop();
    setState(() => isLoading = true);

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null) {
        String filePath = result.files.single.path!;
        String fileName = result.files.single.name;

        // BURASI DEĞİŞTİ: Yeni kütüphane ile okuma yapıyoruz
        String text = "";
        try {
          text = await ReadPdfText.getPDFtext(filePath);
        } catch (e) {
          text = "PDF içeriği okunamadı. Dosya şifreli veya resim formatında olabilir.";
        }

        // Listeye ekle
        setState(() {
          books.insert(0, {
            "title": "PDF: $fileName",
            "content": text
          });
          isLoading = false;
        });

        _readBook("PDF: $fileName", text);
        
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("PDF Hatası: $e");
      setState(() {
        isLoading = false;
        currentTitle = "Dosya okunamadı";
      });
    }
  }

  Future<void> _readBook(String title, String content) async {
    await flutterTts.stop();
    
    // Metin boşsa uyarı ver
    if (content.trim().isEmpty) {
      setState(() {
         currentTitle = "Bu PDF boş veya okunamadı.";
      });
      return;
    }

    String textToRead = content;
    // Çok uzun metinleri kısalt (Demo için)
    if(content.length > 4000) {
      textToRead = content.substring(0, 4000) + "...";
    }

    setState(() {
      currentTitle = "Okunuyor: $title";
      isPlaying = true;
    });

    await flutterTts.speak(textToRead);
  }

  Future<void> _togglePlay() async {
    if (isPlaying) {
      await flutterTts.stop();
      setState(() {
        isPlaying = false;
        currentTitle = "Durduruldu";
      });
    } else {
      setState(() {
         currentTitle = "Lütfen listeden seçim yapın";
      });
    }
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sesli Kütüphane"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLoading ? null : _pickPDF,
        backgroundColor: Colors.teal,
        icon: isLoading 
          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white)) 
          : const Icon(Icons.add),
        label: Text(isLoading ? "Yükleniyor..." : "PDF Oku"),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: books.length,
              itemBuilder: (context, index) {
                bool isPdf = books[index]["title"]!.startsWith("PDF:");
                return Card(
                  color: isPdf ? Colors.orange.shade50 : Colors.white,
                  margin: const EdgeInsets.only(bottom: 15),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(20),
                    leading: Icon(
                      isPdf ? Icons.picture_as_pdf : Icons.menu_book, 
                      size: 40, 
                      color: isPdf ? Colors.orange : Colors.teal
                    ),
                    title: Text(
                      books[index]["title"]!,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      books[index]["content"]!.length > 50 
                        ? "${books[index]["content"]!.substring(0, 50)}..."
                        : books[index]["content"]!,
                      maxLines: 1,
                    ),
                    onTap: () {
                      _readBook(books[index]["title"]!, books[index]["content"]!);
                    },
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              border: const Border(top: BorderSide(color: Colors.teal, width: 2)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    currentTitle,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                FloatingActionButton(
                  onPressed: _togglePlay,
                  backgroundColor: isPlaying ? Colors.red : Colors.grey,
                  mini: true,
                  child: Icon(
                    isPlaying ? Icons.stop : Icons.play_arrow,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}