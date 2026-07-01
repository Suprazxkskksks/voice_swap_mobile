import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('server_url') ?? '';
  }

  static Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = url.trim().endsWith('/')
        ? url.trim().substring(0, url.trim().length - 1)
        : url.trim();
    await prefs.setString('server_url', cleaned);
  }

  static Future<Map<String, dynamic>> registerVoice({
    required String voiceName,
    required File sampleAudio,
  }) async {
    final baseUrl = await getBaseUrl();
    if (baseUrl.isEmpty) {
      throw Exception('خاصك دخل رابط السيرفر أولا من الإعدادات');
    }

    final uri = Uri.parse('$baseUrl/register_voice');
    final request = http.MultipartRequest('POST', uri)
      ..fields['voice_name'] = voiceName
      ..files.add(await http.MultipartFile.fromPath('sample_audio', sampleAudio.path));

    final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200) {
      throw Exception('فشل تسجيل الصوت: ${response.body}');
    }
    return {'success': true, 'body': response.body};
  }

  static Future<List<String>> listVoices() async {
    final baseUrl = await getBaseUrl();
    if (baseUrl.isEmpty) return [];

    final uri = Uri.parse('$baseUrl/voices');
    final response = await http.get(uri).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) return [];

    final body = response.body;
    final match = RegExp(r'\[(.*?)\]').firstMatch(body);
    if (match == null) return [];
    final inner = match.group(1) ?? '';
    return inner
        .split(',')
        .map((e) => e.replaceAll('"', '').trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static Future<File> convertVoice({
    required String voiceId,
    required File messageAudio,
    required String outputPath,
  }) async {
    final baseUrl = await getBaseUrl();
    if (baseUrl.isEmpty) {
      throw Exception('خاصك دخل رابط السيرفر أولا من الإعدادات');
    }

    final uri = Uri.parse('$baseUrl/convert');
    final request = http.MultipartRequest('POST', uri)
      ..fields['voice_id'] = voiceId
      ..files.add(await http.MultipartFile.fromPath('message_audio', messageAudio.path));

    final streamedResponse = await request.send().timeout(const Duration(seconds: 120));
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200) {
      throw Exception('فشل التحويل: ${response.body}');
    }

    final outFile = File(outputPath);
    await outFile.writeAsBytes(response.bodyBytes);
    return outFile;
  }
}
