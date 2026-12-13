import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/supabase_auth_service.dart';
import '../models/onboarding_data.dart';

/// Coalesces edits and ensures a step change waits for the preceding save.
class DraftAutosaver {
  DraftAutosaver(this.data, this.step, this.onError);
  final OnboardingData data;
  final String step;
  final void Function() onError;
  Timer? _timer;
  Future<void> _pending = Future.value();

  void changed() {
    if (!MilexAuth.configured) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 600), () {
      _pending = _pending
          .catchError((_) {})
          .then((_) => OnboardingStore.save(data, step));
      _pending.catchError((_) => onError());
    });
  }

  Future<void> advance(String next) async {
    _timer?.cancel();
    await _pending.catchError((_) {});
    await OnboardingStore.save(data, next);
  }

  void dispose() => _timer?.cancel();
}

/// Private, account-scoped draft. Photos remain in private Storage buckets.
class OnboardingStore {
  static Future<({String step, OnboardingData data})> load() async {
    final client = MilexAuth.client;
    final user = client.auth.currentUser!;
    final row = await client
        .from('onboarding_drafts')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    final draft = MilexAuth.sessionDraft();
    final profile = await client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (profile != null) {
      draft.fullName = profile['full_name'] as String? ?? draft.fullName;
      draft.phoneNumber =
          profile['phone_number'] as String? ?? draft.phoneNumber;
      draft.country = profile['country'] as String? ?? draft.country;
    }
    if (row == null) return (step: 'photo', data: draft);
    final values = Map<String, dynamic>.from(row['data'] as Map);
    draft.fullName = values['fullName'] as String? ?? draft.fullName;
    draft.phoneNumber = values['phoneNumber'] as String? ?? draft.phoneNumber;
    draft.country = values['country'] as String? ?? draft.country;
    draft.licenseNumber = values['licenseNumber'] as String? ?? '';
    draft.issuingCountry = values['issuingCountry'] as String?;
    draft.expirationDate = DateTime.tryParse(
      values['expirationDate'] as String? ?? '',
    );
    draft.city = values['city'] as String? ?? '';
    draft.district = values['district'] as String? ?? '';
    draft.street = values['street'] as String? ?? '';
    draft.building = values['building'] as String? ?? '';
    draft.apartment = values['apartment'] as String? ?? '';
    draft.postalCode = values['postalCode'] as String? ?? '';
    Future<Uint8List?> image(String key, String bucket) async {
      final path = values[key] as String?;
      if (path == null) return null;
      return client.storage.from(bucket).download(path);
    }

    draft.profilePhoto = await image('profilePhoto', 'profile-photos');
    draft.licenseFront = await image('licenseFront', 'identity-documents');
    draft.licenseBack = await image('licenseBack', 'identity-documents');
    return (step: row['step'] as String, data: draft);
  }

  static Future<void> save(OnboardingData draft, String step) async {
    final client = MilexAuth.client;
    final user = client.auth.currentUser;
    if (user == null || (draft.userId != null && draft.userId != user.id)) {
      throw StateError('The account session has changed.');
    }
    final old = await client
        .from('onboarding_drafts')
        .select('data')
        .eq('user_id', user.id)
        .maybeSingle();
    final prior = old == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(old['data'] as Map);
    final uploaded = <(String, String)>[];
    Future<String?> image(Uint8List? bytes, String key, String bucket) async {
      if (bytes == null) return prior[key] as String?;
      if (bytes.length > 10485760) throw StateError('Image exceeds 10 MB.');
      final String mime;
      if (bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47) {
        mime = 'image/png';
      } else if (bytes.length >= 3 &&
          bytes[0] == 0xff &&
          bytes[1] == 0xd8 &&
          bytes[2] == 0xff) {
        mime = 'image/jpeg';
      } else if (bytes.length >= 12 &&
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
        mime = 'image/webp';
      } else {
        throw StateError('Only JPEG, PNG and WebP images are supported.');
      }
      final path =
          '${user.id}/onboarding/${key}_${DateTime.now().microsecondsSinceEpoch}';
      await client.storage
          .from(bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mime),
          );
      uploaded.add((bucket, path));
      return path;
    }

    bool draftSaved = false;
    try {
      final values = <String, dynamic>{
        'fullName': draft.fullName,
        'phoneNumber': draft.phoneNumber,
        'country': draft.country,
        'licenseNumber': draft.licenseNumber,
        'issuingCountry': draft.issuingCountry,
        'expirationDate': draft.expirationDate?.toIso8601String(),
        'city': draft.city,
        'district': draft.district,
        'street': draft.street,
        'building': draft.building,
        'apartment': draft.apartment,
        'postalCode': draft.postalCode,
        'profilePhoto': await image(
          draft.profilePhoto,
          'profilePhoto',
          'profile-photos',
        ),
        'licenseFront': await image(
          draft.licenseFront,
          'licenseFront',
          'identity-documents',
        ),
        'licenseBack': await image(
          draft.licenseBack,
          'licenseBack',
          'identity-documents',
        ),
      };
      if (client.auth.currentUser?.id != user.id) {
        throw StateError('The account session has changed.');
      }
      await client.from('onboarding_drafts').upsert({
        'user_id': user.id,
        'step': step,
        'data': values,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      draftSaved = true;
      await client
          .from('profiles')
          .update({
            'full_name': draft.fullName,
            'country': draft.country,
            'city': draft.city,
            'district': draft.district,
            'street': draft.street,
            'building': draft.building,
            'apartment': draft.apartment,
            'postal_code': draft.postalCode,
            'photo_path': values['profilePhoto'],
          })
          .eq('id', user.id);
      await client.rpc(
        'set_profile_phone',
        params: {'p_country_code': '', 'p_number': draft.phoneNumber},
      );
      for (final item in [
        ('profilePhoto', 'profile-photos'),
        ('licenseFront', 'identity-documents'),
        ('licenseBack', 'identity-documents'),
      ]) {
        final path = prior[item.$1] as String?;
        if (path != null && path != values[item.$1]) {
          try {
            await client.storage.from(item.$2).remove([path]);
          } catch (_) {
            /* The saved draft remains usable. */
          }
        }
      }
    } catch (_) {
      for (final item in draftSaved ? <(String, String)>[] : uploaded) {
        try {
          await client.storage.from(item.$1).remove([item.$2]);
        } catch (_) {
          /* Retry cleanup later. */
        }
      }
      rethrow;
    }
  }
}
