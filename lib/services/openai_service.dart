import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class OpenAIService {
  static const String _apiKey = "BURAYA_API_KEY"; 
  static const String _apiUrl = "https://api.openai.com/v1/chat/completions";

  // Fotoğrafı OpenAI Vision API'ye gönderir
  static Future<String?> analyzeImage(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $_apiKey",
        },
        body: jsonEncode({
          "model": "gpt-4o-mini",
          "messages": [
            {
              "role": "user",
              "content": [
                {"type": "input_text", "text": "Bu fotoğrafı açıklayın."},
                {
                  "type": "input_image",
                  "image_url": "data:image/jpeg;base64,$base64Image"
                }
              ]
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data["choices"][0]["message"]["content"];
      } else {
        print("API Hatası: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Hata: $e");
      return null;
    }
  }
}
