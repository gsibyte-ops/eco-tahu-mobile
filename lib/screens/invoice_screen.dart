import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import '../theme/app_theme.dart';

class InvoiceScreen extends StatefulWidget {
  final Order order;

  const InvoiceScreen({super.key, required this.order});

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  Map<String, dynamic>? _invoiceData;
  bool _isLoading = true;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _loadInvoice();
  }

  Future<void> _loadInvoice() async {
    final token = (await SecureStorageService.readToken()) ?? '';
    if (token.isNotEmpty && widget.order.id > 0) {
      final res = await ApiService().getOrderInvoice(
        token: token,
        orderId: widget.order.id,
      );
      if (mounted && res['success'] == true && res['data'] is Map<String, dynamic>) {
        setState(() {
          _invoiceData = res['data'] as Map<String, dynamic>;
          _isLoading = false;
        });
        return;
      }
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  String _formatRp(num amount) {
    final v = amount.round();
    return 'Rp ${v.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  Future<void> _openPdf() async {
    setState(() => _isDownloading = true);
    try {
      String? url = _invoiceData?['pdf_url']?.toString() ?? widget.order.invoicePdfUrl;
      if (url == null || url.isEmpty) {
        final token = (await SecureStorageService.readToken()) ?? '';
        if (token.isNotEmpty && widget.order.id > 0) {
          final res = await ApiService().getOrderInvoice(token: token, orderId: widget.order.id);
          if (res['success'] == true && res['data'] is Map) {
            url = res['data']['pdf_url']?.toString();
          }
        }
      }

      if (url == null || url.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tautan PDF belum tersedia. Pastikan koneksi internet aktif.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final uri = Uri.parse(url);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membuka file PDF Invoice.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final invNo = _invoiceData?['nomor_invoice']?.toString() ?? o.resolvedInvoiceNumber;
    final tokoNama = _invoiceData?['toko']?['nama']?.toString() ?? 'EcoTahu Jember';
    final tokoAlamat = _invoiceData?['toko']?['alamat']?.toString() ?? 'Jl. Mastrip, Sumbersari, Jember';
    final payStatus = (_invoiceData?['payment_status']?.toString() ?? o.paymentStatus).toLowerCase();
    final ordStatus = (_invoiceData?['order_status']?.toString() ?? o.status).toLowerCase();

    final int subtotal = (_invoiceData?['subtotal'] as num?)?.toInt() ?? o.subtotal;
    final int diskon = (_invoiceData?['diskon'] as num?)?.toInt() ?? o.discount;
    final int ongkir = (_invoiceData?['ongkir'] as num?)?.toInt() ?? o.shippingCost;
    final int kodeUnik = (_invoiceData?['kode_unik'] as num?)?.toInt() ?? o.kodeUnik;
    final int totalHarga = (_invoiceData?['total_harga'] as num?)?.toInt() ?? o.totalPrice;

    String stampLabel = 'MENUNGGU BAYAR';
    Color stampBg = const Color(0xFFFEF3C7);
    Color stampFg = const Color(0xFF92400E);
    if (payStatus == 'refunded') {
      stampLabel = 'REFUNDED';
      stampBg = const Color(0xFFE2E8F0);
      stampFg = const Color(0xFF334155);
    } else if (ordStatus == 'dibatalkan') {
      stampLabel = 'DIBATALKAN';
      stampBg = const Color(0xFFFEE2E2);
      stampFg = const Color(0xFF991B1B);
    } else if (payStatus == 'paid' || ordStatus == 'selesai') {
      stampLabel = 'LUNAS';
      stampBg = const Color(0xFFDCFCE7);
      stampFg = const Color(0xFF166534);
    }

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Invoice Transaksi',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: context.textPrimary),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Unduh PDF',
            onPressed: _isDownloading ? null : _openPdf,
            icon: _isDownloading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Icons.picture_as_pdf_rounded, color: context.brandGreen),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF059669)))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: context.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: context.isDark ? 0.25 : 0.06),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // HEADER INVOICE
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF047857), Color(0xFF0D9488)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tokoNama,
                                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          tokoAlamat,
                                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: stampBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      stampLabel,
                                      style: TextStyle(color: stampFg, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Nomor Invoice', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10)),
                                        Text(invNo, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('Kode Pesanan', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10)),
                                        Text('#${o.orderNumber}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _rowMeta(context, 'Tanggal Transaksi', o.formattedDate),
                              const SizedBox(height: 6),
                              _rowMeta(
                                context,
                                'Metode Bayar',
                                o.bankTujuan != null && o.bankTujuan!.isNotEmpty
                                    ? '${o.paymentMethod} (${o.bankTujuan})'
                                    : o.paymentMethod,
                              ),
                              if (o.vaNumber != null && o.vaNumber!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                _rowMeta(context, 'No. VA / Tujuan', o.vaNumber!),
                              ],
                              const SizedBox(height: 6),
                              _rowMeta(context, 'Pengiriman', o.pickupMethod),
                              if (o.address != null && o.address!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                _rowMeta(context, 'Alamat', o.address!),
                              ],

                              Divider(height: 26, color: context.border),

                              Text(
                                'RINCIAN ITEM',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: context.textMuted),
                              ),
                              const SizedBox(height: 10),

                              ...o.items.map((item) {
                                final isLimbah = item.itemType == 'limbah';
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(item.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary)),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    color: isLimbah ? context.limbahTagBg : context.tahuTagBg,
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    isLimbah ? 'Produk Limbah' : 'Produk Tahu',
                                                    style: TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: isLimbah ? context.brandAmber : context.brandGreen,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${item.qty} × ${_formatRp(item.price)}',
                                                  style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        _formatRp(item.subtotal),
                                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                                      ),
                                    ],
                                  ),
                                );
                              }),

                              Divider(height: 24, color: context.border),

                              _rowAmount(context, 'Subtotal Produk', _formatRp(subtotal)),
                              if (diskon > 0) ...[
                                const SizedBox(height: 6),
                                _rowAmount(context, 'Diskon Order Pertama', '-${_formatRp(diskon)}', valueColor: context.brandGreen),
                              ],
                              const SizedBox(height: 6),
                              _rowAmount(context, 'Ongkos Kirim', _formatRp(ongkir)),
                              if (kodeUnik > 0) ...[
                                const SizedBox(height: 6),
                                _rowAmount(
                                  context,
                                  'Kode Unik Verifikasi (Flip)',
                                  '+${_formatRp(kodeUnik)}',
                                  valueColor: const Color(0xFF0284C7),
                                  bold: true,
                                ),
                              ],

                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: context.tahuTagBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: context.tahuTagBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      o.paymentMethod == 'Transfer' ? 'TOTAL TRANSFER' : 'TOTAL BAYAR',
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                                    ),
                                    Text(
                                      _formatRp(totalHarga),
                                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: context.brandGreen),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),
                              Text(
                                'Invoice elektronik sah diterbitkan oleh $tokoNama tanpa tanda tangan basah.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 10.5, color: context.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isDownloading ? null : _openPdf,
                      icon: _isDownloading
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.download_rounded, color: Colors.white),
                      label: Text(
                        _isDownloading ? 'Menyiapkan PDF...' : 'Unduh / Cetak Invoice PDF Resmi',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _rowMeta(BuildContext context, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(label, style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _rowAmount(BuildContext context, String label, String value, {Color? valueColor, bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: valueColor ?? context.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? context.textPrimary,
          ),
        ),
      ],
    );
  }
}
