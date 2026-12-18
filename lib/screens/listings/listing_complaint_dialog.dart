import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_exception.dart';
import '../../services/complaint_service.dart';

bool canReportListing(AuthProvider auth, Ilan listing) {
  final profile = auth.currentUser;
  return auth.isLoggedIn &&
      !auth.isLoading &&
      !auth.hasSessionError &&
      profile != null &&
      profile.id.isNotEmpty &&
      profile.rol == KullaniciRolu.ogrenci &&
      profile.id != listing.sahipId &&
      listing.durum != IlanDurumu.gizli;
}

enum ComplaintResult { submitted, alreadyReported }

class ListingComplaintDialog extends StatefulWidget {
  const ListingComplaintDialog({
    super.key,
    required this.listing,
    required this.reporterId,
    required this.service,
  });

  final Ilan listing;
  final String reporterId;
  final ComplaintService service;

  @override
  State<ListingComplaintDialog> createState() => _ListingComplaintDialogState();
}

class _ListingComplaintDialogState extends State<ListingComplaintDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _sending = false;
  int? _blockedStatus;
  bool get _blocked => _blockedStatus != null;
  String? _error;

  bool _sameAccount(AuthProvider auth) =>
      auth.isLoggedIn &&
      !auth.hasSessionError &&
      auth.currentUser?.id == widget.reporterId;

  Future<void> _send() async {
    final auth = context.read<AuthProvider>();
    if (_sending ||
        _blocked ||
        !_sameAccount(auth) ||
        !canReportListing(auth, widget.listing)) {
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.service.submit(
        listingId: widget.listing.id,
        reason: _reason.text.trim(),
      );
      if (mounted && _sameAccount(auth)) {
        Navigator.of(context).pop(ComplaintResult.submitted);
      }
    } catch (error) {
      if (mounted && _sameAccount(auth)) {
        setState(() {
          if (error is ApiException &&
              const {401, 403, 404, 409}.contains(error.statusCode)) {
            _blockedStatus = error.statusCode;
          }
          _error = error is ApiException
              ? error.message
              : 'Şikâyet gönderilemedi. Tekrar deneyin.';
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final sameAccount = _sameAccount(auth);
    final allowed = sameAccount && canReportListing(auth, widget.listing);
    final duplicate = sameAccount && _blockedStatus == 409;
    void close() => Navigator.of(
      context,
    ).pop(duplicate ? ComplaintResult.alreadyReported : null);
    return PopScope<ComplaintResult>(
      canPop: !sameAccount || (!_sending && !duplicate),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && duplicate) close();
      },
      child: AlertDialog(
        title: const Text('İlanı Şikâyet Et'),
        scrollable: true,
        content: sameAccount && _blocked
            ? Text(_error!)
            : sameAccount
            ? Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.listing.baslik),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _reason,
                      enabled: allowed && !_sending,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: maxComplaintReasonLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Şikâyet nedeni',
                      ),
                      validator: validateComplaintReason,
                    ),
                    if (_error case final error?)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              )
            : const Text('Oturum değişti. İlanı yeniden açın.'),
        actions: [
          TextButton(
            onPressed: _sending && sameAccount ? null : close,
            child: Text(sameAccount && !_blocked ? 'Vazgeç' : 'Kapat'),
          ),
          if (sameAccount && !_blocked)
            FilledButton(
              onPressed: allowed && !_sending ? _send : null,
              child: Text(_sending ? 'Gönderiliyor…' : 'Gönder'),
            ),
        ],
      ),
    );
  }
}
