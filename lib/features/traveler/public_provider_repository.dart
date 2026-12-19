import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

class PublicProviderRepository {
  static Map<String, dynamic>? publicData(String uid, Map<String, dynamic> b) {
    if (b['profileStatus'] != 'complete' ||
        ![
          'guestHouse',
          'carRental',
          'travelAgency',
        ].contains(b['businessType']))
      return null;
    return {
      'ownerUid': uid,
      'businessType': b['businessType'],
      'name': b['businessName'] ?? '',
      'phone': b['phone'] ?? '',
      'address': b['address'] ?? '',
      'coverImage': b['coverImageRef'] ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static Future<void> publish(String uid, Map<String, dynamic> business) async {
    final data = publicData(uid, business);
    if (data == null) return;
    await FirebaseFirestore.instance
        .collection('publicProviderProfiles')
        .doc(uid)
        .set(data);
  }

  static Future<void> refreshPublished(
    String uid,
    Map<String, dynamic> business,
  ) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    if (await load(uid) != null) await publish(uid, business);
  }

  static Future<Map<String, dynamic>?> load(String uid) async =>
      (await FirebaseFirestore.instance
              .collection('publicProviderProfiles')
              .doc(uid)
              .get())
          .data();
}

String? normalizeProviderPhone(String source) {
  source = source.split('\n').where((line) => !line.contains('@')).join(' ');
  final match = RegExp(r'\+?[\d][\d\s()\-]{6,}[\d]').firstMatch(source);
  if (match == null) return null;
  var phone = match.group(0)!.replaceAll(RegExp(r'[^\d+]'), '');
  if (phone.startsWith('00')) phone = '+${phone.substring(2)}';
  if (phone.startsWith('0')) phone = '+92${phone.substring(1)}';
  if (RegExp(r'^3\d{9}$').hasMatch(phone)) phone = '+92$phone';
  if (!phone.startsWith('+')) phone = '+$phone';
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone) ? phone : null;
}

/// Existing account details become discoverable only after an owner explicitly
/// publishes them. Visiting a dashboard never creates a public contact record.
class ProviderContactPublicationCard extends StatefulWidget {
  const ProviderContactPublicationCard({super.key});
  @override
  State<ProviderContactPublicationCard> createState() =>
      _ProviderContactPublicationCardState();
}

class _ProviderContactPublicationCardState
    extends State<ProviderContactPublicationCard> {
  bool _busy = false;
  Future<void> _publish() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw StateError('Sign in as the business owner first.');
      final b =
          (await FirebaseFirestore.instance
                  .collection('businessProfiles')
                  .doc(uid)
                  .get())
              .data();
      if (b == null || PublicProviderRepository.publicData(uid, b) == null)
        throw StateError('Complete the business profile first.');
      if (normalizeProviderPhone(b['phone'] as String? ?? '') == null)
        throw StateError('Save a valid business phone number first.');
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Publish Business Contact?'),
          content: Text(
            'Signed-in travelers will be able to see your business name, phone, address and cover image, and contact you directly.\n\n${b['businessName']}\n${b['phone']}\n${b['address']}\n\nPrivate account emails are not shared.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Publish'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
      await PublicProviderRepository.publish(uid, b);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Business contact details published for travelers.'),
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();
    return Card.outlined(
      child: ListTile(
        leading: const Icon(Icons.contact_phone_outlined),
        title: const Text('Traveler Contact Details'),
        subtitle: const Text(
          'Publish or refresh your business number and address for Call and WhatsApp.',
        ),
        trailing: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.chevron_right),
        onTap: _busy ? null : _publish,
      ),
    );
  }
}
