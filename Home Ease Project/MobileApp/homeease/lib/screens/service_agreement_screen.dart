import 'dart:io';
import 'package:flutter/foundation.dart';
import '../widgets/private_attachment_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/home_ease_motion.dart';
import '../models/worker_profile.dart';
import '../services/audit_log_service.dart';
import '../services/booking_repository.dart';
import '../services/dispute_repository.dart';
import '../services/hardware_interoperability.dart';
import '../services/localization_service.dart';
import '../services/notification_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/digital_receipt_dialog.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/in_app_chat_sheet.dart';
import '../widgets/p2p_payment_sheet.dart';
import '../widgets/payment_gateway_sheet.dart';

class ServiceAgreementScreen extends StatefulWidget {
  const ServiceAgreementScreen({
    super.key,
    required this.booking,
    required this.worker,
    required this.isWorker,
    required this.onBack,
    required this.onSubmitReceipt,
    required this.onConfirmPayment,
    required this.onRaiseDispute,
    this.onPaymentDisputeSubmitted,
    this.onVerifyArrival,
    this.onPaymentCompleted,
    this.simulationDuration = const Duration(seconds: 2),
  });

  final Booking booking;
  final WorkerProfile worker;
  final bool isWorker;
  final VoidCallback onBack;
  final Function(String txId, String receiptPath) onSubmitReceipt;
  final VoidCallback onConfirmPayment;
  final VoidCallback onRaiseDispute;
  final VoidCallback? onPaymentDisputeSubmitted;
  final VoidCallback? onVerifyArrival;
  final void Function(PaymentResult result)? onPaymentCompleted;
  final Duration simulationDuration;

  @override
  State<ServiceAgreementScreen> createState() => _ServiceAgreementScreenState();
}

class _ServiceAgreementScreenState extends State<ServiceAgreementScreen> {
  final TextEditingController _txController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  String? _receiptAttachmentPath;
  Uint8List? _receiptPreviewBytes;
  bool _isUploadingReceipt = false;
  bool _receiptExpanded = false;
  late String _currentStatus;
  late String _currentPaymentStatus;
  Booking? _updatedBooking;
  PaymentResult? _lastPaymentResult;
  String? _arrivalOtp;
  bool _isLoadingOtp = false;
  bool _isVerifyingOtp = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.booking.status;
    _currentPaymentStatus = widget.booking.paymentStatus;
    _receiptAttachmentPath = widget.booking.receiptUrl;
    _receiptExpanded = _receiptAttachmentPath != null;
    if (widget.booking.transactionId != null && widget.booking.transactionId!.isNotEmpty) {
      _txController.text = widget.booking.transactionId!;
    }
    if (!widget.isWorker) {
      _loadArrivalOtp(fromInit: true);
    }
  }

  /// Loads the household's arrival code (server-side when a backend is connected).
  Future<void> _loadArrivalOtp({bool fromInit = false}) async {
    final repo = BookingRepository();
    if (repo.client == null) {
      // Offline/demo: local code, available synchronously.
      _arrivalOtp = widget.booking.arrivalOtp;
      return;
    }
    if (fromInit) {
      // setState is not allowed inside initState; the first build sees this.
      _isLoadingOtp = true;
    } else {
      setState(() => _isLoadingOtp = true);
    }
    final code = await repo.fetchArrivalOtp(widget.booking);
    if (!mounted) return;
    setState(() {
      _arrivalOtp = code;
      _isLoadingOtp = false;
    });
  }

  @override
  void didUpdateWidget(ServiceAgreementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.booking != oldWidget.booking) {
      _updatedBooking = widget.booking;
    }
    if (widget.booking.status != oldWidget.booking.status) {
      _currentStatus = widget.booking.status;
    }
    if (widget.booking.paymentStatus != oldWidget.booking.paymentStatus) {
      _currentPaymentStatus = widget.booking.paymentStatus;
    }
    if (widget.booking.receiptUrl != oldWidget.booking.receiptUrl && widget.booking.receiptUrl != null) {
      _receiptAttachmentPath = widget.booking.receiptUrl;
    }
  }

  @override
  void dispose() {
    _txController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _attachReceiptPhoto() {
    _showPhotoSourceDialog();
  }

  void _showPhotoSourceDialog() {
    HapticFeedback.lightImpact();
    final isUrdu = LocalizationService.isUrdu;
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isUrdu ? 'رسید کی تصویر منسلک کریں' : 'Attach Receipt Photo',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isUrdu
                    ? 'براہ کرم رسید کی واضح تصویر لیں یا گیلری سے منتخب کریں'
                    : 'Take a clear photo of the payment screenshot or choose from gallery',
                style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'کیمرے سے تصویر لیں' : 'Take Photo (Camera)',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  isUrdu ? 'کیمرہ استعمال کریں' : 'Use device camera to snap receipt',
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadReceipt(ImageSource.camera);
                },
              ),
              const Divider(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.mintSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'گیلری سے منتخب کریں' : 'Choose from Gallery',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  isUrdu ? 'موبائل گیلری سے اپ لوڈ کریں' : 'Select from photo library',
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadReceipt(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadReceipt(ImageSource source) async {
    final picked = await HardwareInteroperability.pickImageWithBytes(source: source);
    if (picked == null || !mounted) return;

    setState(() {
      _receiptAttachmentPath = picked.path;
      _receiptPreviewBytes = picked.bytes;
      _isUploadingReceipt = true;
    });

    try {
      final uploadedPath = await HardwareInteroperability.uploadPhotoToStorage(
        filePath: picked.path,
        bucket: 'receipts',
        bytes: picked.bytes,
        strictRemote: true,
      );
      if (uploadedPath.isEmpty) throw StateError('Receipt upload failed.');
      if (mounted) {
        setState(() {
          _receiptAttachmentPath = uploadedPath;
          _isUploadingReceipt = false;
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService.isUrdu
                ? 'رسید کی تصویر منسلک ہو گئی۔'
                : 'Receipt screenshot uploaded successfully.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _receiptAttachmentPath = null;
          _receiptPreviewBytes = null;
          _isUploadingReceipt = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Receipt upload failed: $e'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
      }
    }
  }

  Widget _buildThumbnailPreview(String path, VoidCallback onRemove, {required bool isUrdu}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomeEaseTheme.brand, width: 1.5),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 56,
              height: 56,
              child: _buildImageWidget(path),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: HomeEaseTheme.statusVerified, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      isUrdu ? 'رسید منسلک ہو گئی' : 'Receipt Attached',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  path.split(RegExp(r'[/\\]')).last,
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.delete_outline_rounded, color: HomeEaseTheme.statusConflict, size: 22),
            tooltip: isUrdu ? 'رسید ہٹائیں' : 'Remove receipt',
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }

  Widget _buildImageWidget(String path) {
    if (HardwareInteroperability.isPrivatePhoto(path)) {
      return PrivateAttachmentImage(
        reference: path,
        placeholder: const Icon(Icons.broken_image_outlined),
      );
    }
    if (_receiptPreviewBytes != null) {
      return Image.memory(
        _receiptPreviewBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    if (kIsWeb || path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    final file = File(path);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    return _fallbackThumb();
  }

  Widget _fallbackThumb() {
    return Container(
      color: HomeEaseTheme.mintSoft,
      alignment: Alignment.center,
      child: const Icon(Icons.receipt_long_rounded, color: HomeEaseTheme.brand, size: 28),
    );
  }

  Future<void> _verifyArrivalOtp() async {
    if (_isVerifyingOtp) return;
    final entered = _otpController.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final isUrdu = LocalizationService.isUrdu;
    setState(() => _isVerifyingOtp = true);
    ArrivalOtpResult result;
    try {
      result = await BookingRepository().verifyArrivalOtp(widget.booking, entered);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isVerifyingOtp = false);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: HomeEaseTheme.statusConflict,
          content: Text(isUrdu ? 'کوڈ کی تصدیق نہیں ہو سکی۔ دوبارہ کوشش کریں۔' : '$e'),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _isVerifyingOtp = false);

    switch (result) {
      case ArrivalOtpResult.verified:
        HapticFeedback.lightImpact();
        setState(() {
          _currentStatus = 'In Progress';
        });
        messenger.showSnackBar(
          SnackBar(content: Text(LocalizationService.tr('otpVerified'))),
        );
        widget.onVerifyArrival?.call();
        break;
      case ArrivalOtpResult.mismatch:
        HapticFeedback.heavyImpact();
        messenger.showSnackBar(
          SnackBar(content: Text(LocalizationService.tr('otpMismatch'))),
        );
        break;
      case ArrivalOtpResult.locked:
        HapticFeedback.heavyImpact();
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: HomeEaseTheme.statusConflict,
            content: Text(isUrdu
                ? 'بہت زیادہ غلط کوششیں۔ گھریلو صارف سے کہیں کہ وہ کوڈ دوبارہ کھولیں۔'
                : 'Too many wrong attempts. Ask the household to reopen their code, then try again.'),
          ),
        );
        break;
      case ArrivalOtpResult.notReady:
        messenger.showSnackBar(
          SnackBar(
            content: Text(isUrdu
                ? 'گھریلو صارف نے ابھی تک کوڈ نہیں کھولا یا بکنگ قبول شدہ نہیں ہے۔'
                : 'The household has not opened their arrival code yet, or this booking is not accepted.'),
          ),
        );
        break;
    }
  }

  Future<void> _openPaymentGateway() async {
    final result = await PaymentGatewaySheet.show(
      context: context,
      booking: widget.booking,
      worker: widget.worker,
      simulationDuration: widget.simulationDuration,
    );

    if (result != null && result.success && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      // Single source of truth for saving the payment; the parent callback
      // only syncs its local list and must not write to the database again.
      try {
        await BookingRepository().completeBookingPayment(
          bookingId: widget.booking.id,
          paymentMethod: result.mode.dbValue,
          txId: result.txId,
        );
      } catch (e) {
        debugPrint('BookingRepository.completeBookingPayment error: $e');
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: HomeEaseTheme.statusConflict,
              content: Text(LocalizationService.isUrdu
                  ? 'ادائیگی محفوظ نہیں ہو سکی۔ براہ کرم دوبارہ کوشش کریں۔ (${result.txId})'
                  : 'Payment ${result.txId} could not be saved. Please try again. ($e)'),
            ),
          );
        }
        return;
      }
      _lastPaymentResult = result;

      if (mounted) {
        setState(() {
          _currentStatus = 'Completed';
        });

        widget.onPaymentCompleted?.call(result);

        await DigitalReceiptDialog.show(
          context,
          paymentResult: result,
          booking: widget.booking,
          worker: widget.worker,
        );
      }
    }
  }

  void _viewDigitalReceipt() {
    final activeBooking = _updatedBooking ?? widget.booking;
    final result = _lastPaymentResult ??
        PaymentResult(
          success: true,
          txId: (activeBooking.transactionId ?? '').isNotEmpty
              ? activeBooking.transactionId!
              : 'REC-${activeBooking.id.length > 8 ? activeBooking.id.substring(0, 8).toUpperCase() : activeBooking.id.toUpperCase()}',
          mode: activeBooking.paymentMethod.toLowerCase() == 'jazzcash'
              ? PaymentMode.jazzcash
              : activeBooking.paymentMethod.toLowerCase() == 'stripe' ||
                      activeBooking.paymentMethod.toLowerCase() == 'bank_transfer'
                  ? PaymentMode.stripe
                  : activeBooking.paymentMethod.toLowerCase() == 'cash'
                      ? PaymentMode.cod
                      : PaymentMode.easypaisa,
          amount: activeBooking.agreedAmount,
          timestamp: DateTime.now(),
          payerIdentifier: 'HomeEase Escrow',
          brand: 'Verified Escrow',
        );

    DigitalReceiptDialog.show(
      context,
      paymentResult: result,
      booking: activeBooking,
      worker: widget.worker,
    );
  }

  void _showReceiptDialog(BuildContext context, String path) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Payment Receipt Proof',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: HomeEaseTheme.brand),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380, maxWidth: double.infinity),
                  child: _buildImageWidget(path),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openP2PPayment() async {
    final activeBooking = _updatedBooking ?? widget.booking;
    final updated = await P2PPaymentSheet.show(
      context: context,
      booking: activeBooking,
      worker: widget.worker,
      onPaymentSent: (b) {
        setState(() {
          _updatedBooking = b;
          _currentPaymentStatus = 'payment_sent';
          _receiptAttachmentPath = b.receiptUrl;
          if (b.transactionId != null && b.transactionId!.isNotEmpty) {
            _txController.text = b.transactionId!;
          }
        });
        widget.onSubmitReceipt(b.transactionId ?? 'TRX-P2P', b.receiptUrl ?? '');
      },
    );

    if (updated != null && mounted) {
      setState(() {
        _updatedBooking = updated;
        _currentPaymentStatus = 'payment_sent';
        _receiptAttachmentPath = updated.receiptUrl;
      });
    }
  }

  Future<void> _workerConfirmPayment() async {
    final activeBooking = _updatedBooking ?? widget.booking;
    try {
      final updated = await BookingRepository().confirmPaymentReceived(
        bookingId: activeBooking.id,
        txId: activeBooking.transactionId ?? _txController.text.trim(),
        paymentMethod: activeBooking.paymentMethod,
      );
      if (!mounted) return;
      setState(() {
        _updatedBooking = updated;
        _currentStatus = 'Completed';
        _currentPaymentStatus = 'confirmed';
      });

      final result = PaymentResult(
        success: true,
        txId: updated.transactionId ??
            (activeBooking.transactionId?.isNotEmpty == true
                ? activeBooking.transactionId!
                : 'P2P-${activeBooking.id.hashCode.abs().toString().padLeft(8, '0').substring(0, 8)}'),
        mode: activeBooking.paymentMethod.toLowerCase() == 'jazzcash'
            ? PaymentMode.jazzcash
            : activeBooking.paymentMethod.toLowerCase() == 'bank_transfer'
                ? PaymentMode.stripe
                : activeBooking.paymentMethod.toLowerCase() == 'cash'
                    ? PaymentMode.cod
                    : PaymentMode.easypaisa,
        amount: activeBooking.agreedAmount,
        timestamp: DateTime.now(),
        payerIdentifier: 'Household Transfer',
        brand: 'P2P Escrow Released',
      );

      _lastPaymentResult = result;

      widget.onConfirmPayment();

      await DigitalReceiptDialog.show(
        context,
        paymentResult: result,
        booking: updated,
        worker: widget.worker,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error confirming payment: $e')),
      );
    }
  }

  Future<void> _workerPaymentNotReceived() async {
    final activeBooking = _updatedBooking ?? widget.booking;
    try {
      await DisputeRepository().createDispute(
        bookingId: activeBooking.id,
        complainantId: activeBooking.workerId,
        respondentId: activeBooking.householdId,
        category: 'Payment Not Received',
        description:
            'Worker reported payment of PKR ${activeBooking.agreedAmount.toStringAsFixed(0)} was not received in their account despite household marking payment_sent.',
        evidencePath: activeBooking.receiptUrl ?? _receiptAttachmentPath,
      );

      final updated = await BookingRepository().updateBookingStatus(activeBooking.id, 'Disputed');
      if (!mounted) return;
      setState(() {
        _updatedBooking = updated;
        _currentStatus = 'Disputed';
      });

      final shortId = activeBooking.id.length > 8
          ? activeBooking.id.substring(0, 8)
          : activeBooking.id;
      AuditLogService().logEvent(
        actionType: 'dispute',
        title: 'Payment Dispute Filed by Worker',
        description: 'Worker reported payment not received for booking #$shortId.',
        actor: 'Worker (${widget.worker.name})',
        severity: 'warning',
      );
      await NotificationService().addNotification(
        NotificationModel(
          id: 'notif_disp_pay_${DateTime.now().millisecondsSinceEpoch}',
          userId: activeBooking.householdId,
          title: 'Payment Dispute Opened',
          titleUrdu: 'ادائیگی کا تنازعہ درج کیا گیا ہے',
          message:
              'Worker reported payment was not received for booking #$shortId. Admin is reviewing.',
          messageUrdu:
              'ورکر نے بکنگ #$shortId کی ادائیگی موصول نہ ہونے کی شکایت درج کی ہے۔ ایڈمن جائزہ لے رہا ہے۔',
          type: 'Dispute',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService.isUrdu
              ? 'تنازعہ ایڈمن کو ارسال کر دیا گیا۔'
              : 'Payment dispute filed for administrative arbitration.'),
          backgroundColor: HomeEaseTheme.statusConflict,
        ),
      );

      (widget.onPaymentDisputeSubmitted ?? widget.onRaiseDispute)();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error submitting dispute: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final booking = _updatedBooking ?? widget.booking;
    final worker = widget.worker;
    final isWorker = widget.isWorker;
    final statusLower = _currentStatus.toLowerCase().replaceAll(' ', '_');
    final isAccepted = statusLower == 'accepted';
    final isInProgress = statusLower == 'in_progress';
    final isCompleted = statusLower == 'completed';
    final isDisputed = statusLower == 'disputed';

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AppScaffold(
        title: LocalizationService.tr('viewAgreement'),
        subtitle: 'Agreement ID: AG-${booking.id.hashCode.abs().toString().take(6)}',
        onBack: widget.onBack,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Agreement Terms Card
            HomeEaseCard(
              color: HomeEaseTheme.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isUrdu ? 'معاہدے کی شرائط' : 'Agreement Terms',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: HomeEaseTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_month_outlined),
                    title: Text(worker.role),
                    subtitle: Text(
                      '${MaterialLocalizations.of(context).formatFullDate(booking.bookingDate)}\n'
                      '${booking.startTime.format(context)} – ${booking.endTime.format(context)}',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(isUrdu ? 'پتہ' : 'Service address'),
                    subtitle: Text(booking.address),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.payments_outlined),
                    title: Text(isUrdu ? 'طے شدہ رقم' : 'Agreed rate'),
                    subtitle: Text('PKR ${booking.agreedAmount.toStringAsFixed(0)}'),
                  ),
                  const Divider(),
                  Text(
                    'Service scope: General house tasks as requested in booking notes: "${booking.notes.isNotEmpty ? booking.notes : 'No extra notes provided.'}"\n\n'
                    'Cancellation: Allowed up to 2 hours before the service starts.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6),
                  ),
                  if (isAccepted || isInProgress || isCompleted || isDisputed) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('agreement_chat_button'),
                        onPressed: () {
                          InAppChatSheet.show(
                            context,
                            recipientId: isWorker ? booking.householdId : worker.id,
                            bookingId: booking.id,
                            recipientName: isWorker ? 'Household Employer' : worker.name,
                            recipientRole: isWorker ? 'Household' : worker.role,
                            recipientPhone: isWorker ? null : worker.phone,
                            serviceContext: '${worker.role} Booking',
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: Text(
                          isUrdu
                              ? (isWorker ? 'گھریلو صارف سے چیٹ کریں' : 'ورکر سے چیٹ کریں')
                              : (isWorker ? 'Chat with Household' : 'Chat with Worker'),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HomeEaseTheme.brand,
                          backgroundColor: HomeEaseTheme.mintSoft,
                          side: BorderSide(color: HomeEaseTheme.brand.withValues(alpha: 0.35)),
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (!isWorker) ...[
              // =================== Household View ===================
              if (isAccepted || isInProgress) ...[
                // Arrival OTP Card for Household
                HomeEaseCard(
                  color: HomeEaseTheme.brand.withValues(alpha: 0.05),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.brand,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.security_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  LocalizationService.tr('arrivalOtpTitle'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: HomeEaseTheme.brand,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  LocalizationService.tr('shareOnArrival'),
                                  style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: HomeEaseTheme.brand, width: 1.5),
                            ),
                            child: Text(
                              _arrivalOtp ?? (_isLoadingOtp ? '····' : '----'),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 4,
                                color: HomeEaseTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_arrivalOtp == null && !_isLoadingOtp) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => _loadArrivalOtp(),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(isUrdu ? 'کوڈ لوڈ نہیں ہو سکا — دوبارہ کوشش کریں' : 'Could not load code — retry'),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        LocalizationService.tr('arrivalInstructions'),
                        style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Escrow Hold Banner for Household (When payment has been marked sent)
                if (_currentPaymentStatus == 'payment_sent') ...[
                  HomeEaseCard(
                    color: HomeEaseTheme.surfaceHigh, // Amber 100
                    child: Row(
                      children: [
                        const Icon(Icons.lock_clock_rounded, color: HomeEaseTheme.statusPending, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isUrdu ? 'ایسکرو ہولڈ فعال ہے (ادائیگی بھیج دی گئی)' : 'Escrow Hold Active (Payment Sent)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: HomeEaseTheme.statusPending,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isUrdu
                                    ? 'آپ کی رسید جمع ہو چکی ہے۔ ورکر کے اپنے اکاؤنٹ میں رقم کی تصدیق کا انتظار ہے۔'
                                    : 'Payment receipt uploaded. Funds are held in escrow until worker confirms receipt.',
                                style: const TextStyle(fontSize: 11.5, color: HomeEaseTheme.statusPending),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Primary: Instant Payment Gateway (Recommended)
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.flash_on_rounded, color: HomeEaseTheme.brand, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  LocalizationService.tr('instantPaymentTitle'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: HomeEaseTheme.brand,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Easypaisa • JazzCash • Stripe Card • P2P Escrow',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: HomeEaseTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        LocalizationService.tr('instantPaymentSubtitle'),
                        style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: 14),
                      HomeEaseButton(
                        label: LocalizationService.tr('payViaGateway'),
                        onPressed: _openPaymentGateway,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          key: const Key('open_p2p_payment_button'),
                          onPressed: _openP2PPayment,
                          icon: const Icon(Icons.currency_exchange_rounded, size: 18),
                          label: Text(
                            isUrdu ? 'پی ٹو پی ایسکرو ادائیگی' : 'Pay via P2P Escrow',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HomeEaseTheme.brand,
                            side: const BorderSide(color: HomeEaseTheme.brand, width: 1.5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Secondary / Manual: Submit Payment Receipt Card (Enabled for Accepted & In Progress)
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Collapsed by default: the gateway above is the simple path;
                      // a manual transfer receipt is the fallback.
                      InkWell(
                        key: const Key('receipt_section_toggle'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _receiptExpanded = !_receiptExpanded),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SectionLabel(isUrdu ? 'ادائیگی کی رسید جمع کرائیں' : 'Submit Payment Receipt'),
                                    const SizedBox(height: 2),
                                    Text(
                                      isUrdu
                                          ? 'کسی اور طریقے سے ادائیگی کی؟ رسید یہاں لگائیں۔'
                                          : 'Paid another way? Attach your transfer receipt.',
                                      style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.onDarkMuted),
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedRotation(
                                turns: _receiptExpanded ? 0.5 : 0,
                                duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
                                child: const Icon(Icons.expand_more_rounded, color: HomeEaseTheme.onDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
                        curve: HomeEaseTheme.curveEmphasized,
                        alignment: Alignment.topCenter,
                        child: !_receiptExpanded
                            ? const SizedBox(width: double.infinity)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                      const SizedBox(height: 8),
                      Text(
                        'Please transfer PKR ${booking.agreedAmount.toStringAsFixed(0)} manually to the worker via EasyPaisa or JazzCash:\n\n'
                        '• Account Title: ${worker.payoutAccountTitle?.isNotEmpty == true ? worker.payoutAccountTitle : worker.name}\n'
                        '• Account / Mobile: ${worker.payoutAccountNumber?.isNotEmpty == true ? worker.payoutAccountNumber : (worker.phone ?? 'Contact worker for account')}\n\n'
                        'Once done, enter the transaction ID/reference and select the receipt picture.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _txController,
                        decoration: const InputDecoration(
                          hintText: 'Enter Transaction Reference ID (e.g. 918237198)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _receiptAttachmentPath != null
                          ? _buildThumbnailPreview(
                              _receiptAttachmentPath!,
                              () {
                                setState(() {
                                  _receiptAttachmentPath = null;
                                });
                              },
                              isUrdu: isUrdu,
                            )
                          : GestureDetector(
                              onTap: _attachReceiptPhoto,
                              child: Container(
                                height: 96,
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: HomeEaseTheme.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: HomeEaseTheme.outline,
                                    width: 1.5,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.add_photo_alternate_rounded, color: HomeEaseTheme.brand, size: 30),
                                    const SizedBox(height: 6),
                                    Text(
                                      isUrdu ? 'رسید کی تصویر منسلک کرنے کے لیے ٹیپ کریں' : 'Tap to attach receipt screenshot',
                                      style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      const SizedBox(height: 16),
                      HomeEaseButton(
                        label: _isUploadingReceipt
                            ? 'Uploading receipt...'
                            : (isUrdu ? 'رسید جمع کرائیں' : 'Submit Payment Receipt'),
                        onPressed: () async {
                          if (_isUploadingReceipt) return;
                          if (_receiptAttachmentPath == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please attach the receipt screenshot.')),
                            );
                            return;
                          }
                          final txId = _txController.text.trim();
                          final messenger = ScaffoldMessenger.of(context);

                          try {
                            final updated = await BookingRepository().markPaymentSent(
                              bookingId: booking.id,
                              paymentMethod: 'easypaisa',
                              receiptPath: _receiptAttachmentPath,
                              transactionId: txId.isNotEmpty ? txId : null,
                            );
                            if (mounted) {
                              setState(() {
                                _updatedBooking = updated;
                                _currentPaymentStatus = 'payment_sent';
                              });
                            }
                            widget.onSubmitReceipt(
                              updated.transactionId ?? txId,
                              _receiptAttachmentPath!,
                            );
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Failed to submit receipt: $e'),
                                  backgroundColor: HomeEaseTheme.statusConflict,
                                ),
                              );
                            }
                          }
                        },
                      ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('household_report_dispute_button'),
                    onPressed: widget.onRaiseDispute,
                    icon: const Icon(Icons.report_problem_outlined, size: 18),
                    label: Text(
                      LocalizationService.tr('dispute'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HomeEaseTheme.statusConflict,
                      side: BorderSide(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.45)),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ] else if (isCompleted) ...[
                HomeEaseCard(
                  color: HomeEaseTheme.statusVerified.withValues(alpha: 0.1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: HomeEaseTheme.statusVerified, size: 36),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUrdu ? 'ادائیگی مکمل ہو گئی' : 'Payment Confirmed',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: HomeEaseTheme.statusVerified,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isUrdu ? 'یہ سروس کامیابی سے مکمل ہو گئی ہے۔ ہوم ایز استعمال کرنے کا شکریہ!' : 'This service is completed. Thank you for using HomeEase!',
                                  style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      HomeEaseButton(
                        label: LocalizationService.tr('viewReceipt'),
                        icon: Icons.receipt_long_rounded,
                        onPressed: _viewDigitalReceipt,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('household_completed_dispute_button'),
                          onPressed: widget.onRaiseDispute,
                          icon: const Icon(Icons.report_problem_outlined, size: 18),
                          label: Text(
                            LocalizationService.tr('dispute'),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HomeEaseTheme.statusConflict,
                            side: BorderSide(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.45)),
                            minimumSize: const Size(double.infinity, 48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (isDisputed) ...[
                HomeEaseCard(
                  color: HomeEaseTheme.statusConflict.withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      const Icon(Icons.gavel_rounded, color: HomeEaseTheme.statusConflict, size: 36),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUrdu ? 'معاملہ زیر تفتیش ہے' : 'Transaction Under Dispute',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: HomeEaseTheme.statusConflict,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isUrdu ? 'اس بکنگ کے خلاف تنازعہ درج کر دیا گیا ہے۔ ایڈمن ٹیم شواہد کا جائزہ لے رہی ہے۔' : 'A dispute has been opened for this booking. Admin is currently reviewing payment evidence.',
                              style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: HomeEaseTheme.brandSoft),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Booking Status: $_currentStatus',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isUrdu ? 'اگر ورکر نے کام قبول کر لیا ہے تو آپ یہاں ادائیگی جمع کرا سکتے ہیں۔' : 'If the worker accepted the job, you will be prompted to submit payment details here.',
                        style: const TextStyle(fontSize: 12, color: HomeEaseTheme.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ] else ...[
              // =================== Worker View ===================
              if (isAccepted) ...[
                // Arrival OTP Verification Card for Worker (When Accepted)
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.pin_rounded, color: HomeEaseTheme.brand, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  LocalizationService.tr('verifyArrival'),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: HomeEaseTheme.textPrimary),
                                ),
                                Text(
                                  isUrdu ? 'سروس شروع کرنے کے لیے گھریلو صارف سے کوڈ مانگیں' : 'Ask household employer for 4-digit OTP to start service',
                                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        decoration: InputDecoration(
                          counterText: '',
                          prefixIcon: const Icon(Icons.key_rounded, color: HomeEaseTheme.brand),
                          hintText: LocalizationService.tr('enterArrivalOtp'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isVerifyingOtp ? null : _verifyArrivalOtp,
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: Text(
                            LocalizationService.tr('verifyArrival'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: HomeEaseTheme.actionFill,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (isAccepted || isInProgress) ...[
                // Payment Receipt Review & Confirmation Card (Binance P2P Escrow)
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0B90B).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.verified_user_rounded, color: HomeEaseTheme.statusPending, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUrdu ? 'ادائیگی کی رسید کا جائزہ' : 'Review Payment Receipt',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: HomeEaseTheme.brand,
                                  ),
                                ),
                                Text(
                                  isUrdu ? 'گھریلو صارف کی جانب سے بھیجی گئی رقم کی تصدیق کریں' : 'Verify incoming transfer from household',
                                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (_currentPaymentStatus == 'payment_sent') ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.surfaceHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF59E0B)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.shield_rounded, color: HomeEaseTheme.statusPending, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isUrdu ? 'ادائیگی بھیج دی گئی (ایسکرو ہولڈ)' : 'Payment Sent (Escrow Hold Active)',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: HomeEaseTheme.statusPending,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isUrdu
                                          ? 'براہ کرم اپنے اکاؤنٹ میں رقم کی تصدیق کریں۔ تسلی ہونے پر "ادائیگی موصول ہو گئی" دبائیں۔'
                                          : 'Check your account before releasing escrow. If funds are not received, tap "Payment Not Received".',
                                      style: const TextStyle(fontSize: 11, color: HomeEaseTheme.statusPending),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: HomeEaseTheme.outline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.receipt_long_rounded, color: HomeEaseTheme.brand, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Payment Submission Details',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: HomeEaseTheme.textPrimary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('• Reference / TRX ID: ${(booking.transactionId ?? '').isNotEmpty ? booking.transactionId : (_txController.text.trim().isNotEmpty ? _txController.text.trim() : 'Not provided')}',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text('• Agreed Amount: PKR ${booking.agreedAmount.toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: HomeEaseTheme.brand)),
                            const SizedBox(height: 2),
                            Text('• Channel: ${booking.paymentMethod.toUpperCase()}',
                                style: const TextStyle(fontSize: 12.5)),
                            const SizedBox(height: 12),

                            // Receipt Thumbnail Preview with tap-to-expand
                            if (booking.receiptUrl != null || _receiptAttachmentPath != null) ...[
                              InkWell(
                                onTap: () => _showReceiptDialog(
                                  context,
                                  booking.receiptUrl ?? _receiptAttachmentPath!,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: HomeEaseTheme.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: HomeEaseTheme.brand.withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 54,
                                          height: 54,
                                          child: _buildImageWidget(booking.receiptUrl ?? _receiptAttachmentPath!),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Row(
                                              children: [
                                                Icon(Icons.zoom_in_rounded, size: 16, color: HomeEaseTheme.brand),
                                                SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    'Receipt Screenshot Attached',
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HomeEaseTheme.brand),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              isUrdu ? 'بڑی تصویر دیکھنے کے لیے ٹیپ کریں' : 'Tap to preview full screenshot',
                                              style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: HomeEaseTheme.muted),
                                    ],
                                  ),
                                ),
                              ),
                            ] else ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: HomeEaseTheme.surfaceHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.info_outline_rounded, size: 18, color: HomeEaseTheme.muted),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        isUrdu
                                            ? 'گھریلو صارف کی جانب سے رسید کی تصویر کا انتظار ہے۔'
                                            : 'Awaiting receipt attachment from household employer.',
                                        style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Two P2P Action Buttons: 'Payment Not Received' & 'Confirm Payment Received'
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('worker_payment_not_received_button'),
                              icon: const Icon(Icons.report_problem_outlined, size: 18),
                              onPressed: _workerPaymentNotReceived,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: HomeEaseTheme.statusConflict,
                                side: const BorderSide(color: HomeEaseTheme.statusConflict, width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              label: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isUrdu ? 'رقم نہیں ملی' : 'Payment Not Received',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                                  ),
                                  Text(
                                    isUrdu ? 'تنازعہ درج کریں' : 'Raise Dispute',
                                    style: const TextStyle(fontSize: 10, color: HomeEaseTheme.statusConflict),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('worker_confirm_payment_button'),
                              icon: const Icon(Icons.check_circle_rounded, size: 18),
                              onPressed: _workerConfirmPayment,
                              style: FilledButton.styleFrom(
                                backgroundColor: HomeEaseTheme.statusVerified,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              label: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isUrdu ? 'ادائیگی موصول ہو گئی' : 'Confirm Payment Received',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                                  ),
                                  Text(
                                    isUrdu ? 'ادائیگی کی تصدیق کریں' : 'Confirm Payment',
                                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          key: const Key('worker_report_dispute_with_photo_button'),
                          onPressed: widget.onRaiseDispute,
                          icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                          label: Text(
                            isUrdu
                                ? 'تصویر کے ساتھ تفصیلی تنازعہ درج کریں'
                                : 'File Detailed Dispute with Photo Evidence',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: HomeEaseTheme.statusConflict,
                            minimumSize: const Size(0, 48),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (isCompleted) ...[
                HomeEaseCard(
                  color: HomeEaseTheme.statusVerified.withValues(alpha: 0.1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: HomeEaseTheme.statusVerified, size: 36),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUrdu ? 'ادائیگی مکمل ہو گئی' : 'Payment Confirmed',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: HomeEaseTheme.statusVerified,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isUrdu ? 'یہ سروس مکمل ہو گئی ہے اور رقم کی تصدیق ہو چکی ہے۔' : 'This service is completed and payment has been confirmed.',
                                  style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('worker_completed_dispute_button'),
                          onPressed: widget.onRaiseDispute,
                          icon: const Icon(Icons.report_problem_outlined, size: 18),
                          label: Text(
                            LocalizationService.tr('dispute'),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HomeEaseTheme.statusConflict,
                            side: BorderSide(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.45)),
                            minimumSize: const Size(double.infinity, 48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Text(
                    'Booking Status for Worker: $_currentStatus',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

extension StringExtension on String {
  String take(int n) => length <= n ? this : substring(0, n);
}
