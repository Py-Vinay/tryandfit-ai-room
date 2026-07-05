import 'dart:typed_data';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ai_outfit_description.dart';
import '../models/tryon_result.dart';

class GeminiService {
  late final GenerativeModel _model;

  GeminiService() {
    _model = FirebaseAI.vertexAI().generativeModel(
      model: 'gemini-2.5-flash-image',
      generationConfig: GenerationConfig(
        responseModalities: [ResponseModalities.image, ResponseModalities.text],
      ),
      safetySettings: [
        SafetySetting(
            HarmCategory.harassment, HarmBlockThreshold.none, null),
        SafetySetting(
            HarmCategory.hateSpeech, HarmBlockThreshold.none, null),
        SafetySetting(
            HarmCategory.sexuallyExplicit, HarmBlockThreshold.none, null),
        SafetySetting(
            HarmCategory.dangerousContent, HarmBlockThreshold.none, null),
      ],
    );
  }

  Future<Uint8List> generateTryOn({
    required Uint8List userPhotoBytes,
    required String userImageName,
    String? userPhotoMimeType,
    Uint8List? outfitPhotoBytes,
    String? outfitImageName,
    String? outfitPhotoMimeType,
    AiOutfitDescription? aiDescription,
    OutfitSource? outfitSource,
    String? outfitName,
  }) async {
    final parts = <Part>[];
    final userMime = userPhotoMimeType ?? 'image/jpeg';
    final outfitMime = outfitPhotoMimeType ?? 'image/jpeg';
    debugPrint('[GeminiService] userMime=$userMime outfitMime=$outfitMime');

    if (outfitPhotoBytes != null && outfitImageName != null) {
      parts.add(TextPart('Image 1 ($userImageName):'));
      parts.add(InlineDataPart(userMime, userPhotoBytes));
      parts.add(TextPart('Image 2 ($outfitImageName):'));
      parts.add(InlineDataPart(outfitMime, outfitPhotoBytes));
      parts.add(TextPart(_buildSwapPrompt()));
    } else {
      final description = aiDescription?.toPrompt() ??
          (outfitName != null ? 'Outfit: $outfitName' : 'a stylish outfit');
      parts.add(TextPart(_buildDescriptionPrompt(userImageName, description)));
      parts.add(InlineDataPart(userMime, userPhotoBytes));
    }

    final response = await _model.generateContent([Content.multi(parts)]);

    debugPrint('[GeminiService] promptFeedback: '
        'blockReason=${response.promptFeedback?.blockReason}, '
        'message=${response.promptFeedback?.blockReasonMessage}');
    debugPrint('[GeminiService] candidate count: ${response.candidates.length}');
    for (final candidate in response.candidates) {
      debugPrint('[GeminiService] finishReason=${candidate.finishReason} '
          'finishMessage=${candidate.finishMessage} '
          'safetyRatings=${candidate.safetyRatings?.map((r) => '${r.category}:${r.probability}').join(', ')}');
    }

    String? responseText;
    for (final candidate in response.candidates) {
      for (final part in candidate.content.parts) {
        if (part is InlineDataPart) {
          debugPrint('[GeminiService] image returned. '
              'Model text alongside it: ${responseText ?? "(none yet)"}');
          return part.bytes;
        }
        if (part is TextPart) {
          responseText = part.text;
          debugPrint('[GeminiService] model text: $responseText');
        }
      }
    }

    throw Exception(
      'Gemini response contained no image data.'
      '${responseText != null ? ' Model said: $responseText' : ''}',
    );
  }

  static String _buildSwapPrompt() =>
      'A high-resolution, photorealistic photo of the person from Image 1, '
      'keeping their exact identity, facial features, hairstyle, body shape '
      'and pose unchanged.\n\n'
      'Completely remove every piece of clothing they are currently '
      'wearing — including sleeves, collars, or any fabric that extends '
      'further than the new garment — and replace it entirely with the '
      'garment from Image 2, matching its exact color, pattern, sleeve/leg '
      'length, shape and style. Do this even if the garment from Image 2 '
      'looks broadly similar in style to what they are currently wearing '
      '(for example, both being a patterned button-up shirt) — never treat '
      'a similar-looking garment as already matching, always perform a '
      'full pixel-level replacement. If the garment from Image 2 has a '
      'complex pattern (plaid, checkered, striped, printed, etc.), '
      'reproduce that exact pattern faithfully, including its colors and '
      'the placement of collar, buttons, cuffs and pockets — do not '
      'simplify, blur, or approximate it. Only include structural details '
      '(pockets, buttons, zippers, seams, logos, etc.) that are clearly '
      'visible in Image 2 — count them exactly as shown, and place each '
      'one on the same left-or-right side of the garment as it appears '
      'in Image 2. Do not mirror, flip, or horizontally reverse the '
      'garment or any of its details — a logo or pocket on the wearer\'s '
      'left in Image 2 must stay on the wearer\'s left in the output, '
      'never moved to the opposite side. Do not add, duplicate, or '
      'invent any detail that isn\'t clearly visible, even '
      'if part of the garment is partially hidden by the pose or angle in '
      'Image 2 — in that case, keep the hidden part plain rather than '
      'guessing at what might be there. The new garment must drape '
      'realistically over their body, following the contours and volume '
      'of their actual pose.\n\n'
      'Where the new garment exposes more skin than their original '
      'clothing did (for example bare arms if the new garment has shorter '
      'sleeves), fill that area with their natural skin tone and texture, '
      'matching the rest of their visible skin — do not leave any part of '
      'the original garment visible underneath or around the new one.\n\n'
      'Keep the original lighting, shadows and background from Image 1 '
      'unchanged. The transition between skin and the new garment must be '
      'seamless and anatomically correct.';

  static String _buildDescriptionPrompt(
          String userImageName, String description) =>
      'You are a virtual try-on AI. I am providing one image:\n'
      '- Image 1 ($userImageName): A person (the user)\n\n'
      'Your task: Generate a single photorealistic image of the person from '
      'Image 1 ($userImageName) wearing the following outfit — $description.\n\n'
      'Rules you must follow:\n'
      '1. Keep the person\'s face, skin tone, body shape, hair and pose exactly the same as Image 1 ($userImageName)\n'
      '2. Replace ONLY the clothing with the described outfit\n'
      '3. Keep the background from Image 1 ($userImageName)\n'
      '4. Output must look like a real photograph, not an illustration\n'
      '5. Do NOT return the original image — generate a NEW image only\n\n'
      'Generate the try-on image now.';
}

final geminiServiceProvider =
    Provider<GeminiService>((_) => GeminiService());
