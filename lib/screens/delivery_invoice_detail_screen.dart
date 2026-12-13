import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../utils/app_colors.dart';
import '../services/api_service.dart';

class DeliveryInvoiceDetailScreen extends StatefulWidget {
  final Map<dynamic, dynamic> invoice;
  const DeliveryInvoiceDetailScreen({super.key, required this.invoice});

  @override
  State<DeliveryInvoiceDetailScreen> createState() => _DeliveryInvoiceDetailScreenState();
}

class _DeliveryInvoiceDetailScreenState extends State<DeliveryInvoiceDetailScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoadingItems = false;
  bool _isScanning = false;
  bool _isSubmittingReview = false;

  // Prepared items (the ones that can be reviewed)
  List<Map<String, dynamic>> _items = [];
  // Items of this invoice still being prepared in the warehouse
  List<Map<String, dynamic>> _inPrepItems = [];
  int get _inPrepCount => _inPrepItems.length;

  // Item tabs: 0 = to review, 1 = reviewed, 2 = in preparation
  static const int _tabToReview = 0;
  static const int _tabReviewed = 1;
  static const int _tabInPrep = 2;
  int _itemsTab = _tabToReview;

  bool _isReviewedItem(Map<String, dynamic> item) =>
      (item['reviewStatus'] ?? 'PENDING').toString().toUpperCase() != 'PENDING';

  /// Items shown by the selected tab.
  List<Map<String, dynamic>> get _tabItems {
    switch (_itemsTab) {
      case _tabReviewed:
        return _items.where(_isReviewedItem).toList();
      case _tabInPrep:
        return _inPrepItems;
      default:
        return _items.where((i) => !_isReviewedItem(i)).toList();
    }
  }

  String _searchQuery = '';
  String _selectedLocationSection = 'ALL';

  late Map<String, dynamic> _invoiceData;

  @override
  void initState() {
    super.initState();
    _invoiceData = Map<String, dynamic>.from(widget.invoice);
    _fetchItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Fetch items directly from /DeliveryReview/GetInvoiceDetails
  Future<void> _fetchItems() async {
    setState(() => _isLoadingItems = true);
    final int invoiceId = int.tryParse(_invoiceData['id']?.toString() ?? '0') ?? 0;
    final response = await _apiService.getInvoiceDetails(invoiceId);
    if (mounted) {
      setState(() {
        _isLoadingItems = false;
        if (response['success']) {
          final allItems = (response['data'] as List<dynamic>? ?? []);
          // An item is prepared when it has a cart number. An old invoice with no cart at
          // all was never prepared item by item, so all its items count as prepared.
          bool hasCart(dynamic i) => (i['cartNumber'] ?? '').toString().trim().isNotEmpty;
          final bool anyCart = allItems.any(hasCart);
          final rawItems = allItems.where((i) => !anyCart || hasCart(i)).toList();
          _inPrepItems = allItems
              .where((i) => anyCart && !hasCart(i))
              .map((i) => <String, dynamic>{...Map<String, dynamic>.from(i as Map), 'reviewStatus': 'IN_PREP'})
              .toList();
          _items = rawItems.map((item) {
            final mapItem = Map<String, dynamic>.from(item as Map);
            final double currentQtyCounted = double.tryParse(mapItem['qtyCounted']?.toString() ?? '0') ?? 0.0;
            // Expected quantity = what the preparer put on the cart (falls back to the invoice qty)
            final double origQty = _expectedQty(mapItem);
            String status = (mapItem['reviewStatus'] ?? '').toString().toUpperCase();
            if (status.isEmpty || status == 'PENDING') {
              if (currentQtyCounted > 0) {
                status = (currentQtyCounted == origQty) ? 'COMPLETED' : 'SHORTAGE';
              } else {
                status = 'PENDING';
              }
            }
            return {
              ...mapItem,
              'qtyCounted': currentQtyCounted,
              'reviewStatus': status,
            };
          }).toList();
        } else {
          _showSnackBar(response['message'] ?? 'فشل في تحميل أصناف الفاتورة', isError: true);
        }
      });
    }
  }

  Future<void> _saveItemReview({
    required Map<String, dynamic> item,
    required double newQty,
    required String reviewStatus,
    String? notes,
  }) async {
    if (newQty < 0) return;

    final int detailId = int.tryParse((item['detailId'] ?? item['id'] ?? 0).toString()) ?? 0;
    final int invoiceId = int.tryParse(_invoiceData['id']?.toString() ?? '0') ?? 0;
    final double targetQty = _expectedQty(item);

    if (detailId == 0) {
      _showSnackBar('خطأ: معرّف بند الفاتورة غير معروف (detailId = 0)', isError: true);
      return;
    }

    final double oldQtyCounted = double.tryParse(item['qtyCounted']?.toString() ?? '0') ?? 0.0;
    final String oldStatus = (item['reviewStatus'] ?? 'PENDING').toString();
    final String? oldNotes = item['notes']?.toString();

    // Optimistic local UI update
    setState(() {
      item['qtyCounted'] = newQty;
      item['reviewStatus'] = reviewStatus;
      item['notes'] = notes;
    });

    final response = await _apiService.saveInvoiceItemCount(
      invoiceId: invoiceId,
      detailId: detailId,
      qtyCounted: newQty,
      reviewStatus: reviewStatus,
      notes: notes,
    );

    bool isSuccess = response['success'] == true;

    // Resilient Fallback: If SaveItemCount failed (e.g. backend endpoint not yet reloaded),
    // sync via updateItemReview so the user workflow is never interrupted
    if (!isSuccess) {
      final int isReviewed = (reviewStatus == 'COMPLETED' || newQty == targetQty) ? 1 : 0;
      final fallback = await _apiService.updateItemReview(
        invoiceId: invoiceId,
        detailId: detailId,
        isReviewed: isReviewed,
        reviewAll: false,
      );
      if (fallback['success'] == true) {
        isSuccess = true;
      }
    }

    if (mounted) {
      if (!isSuccess) {
        // Revert local optimistic update
        setState(() {
          item['qtyCounted'] = oldQtyCounted;
          item['reviewStatus'] = oldStatus;
          item['notes'] = oldNotes;
        });
        _showSnackBar(response['message'] ?? 'فشل حفظ مراجعة الصنف', isError: true);
      } else {
        _showSnackBar('تم تسجيل مراجعة الصنف بنجاح');
      }
    }
  }

  String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  /// The reviewed quantity is always compared with the INVOICE quantity. The quantity the
  /// preparer put on the cart is shown for information only (invoice 5, cart 4, counted 4
  /// is still a shortage against the invoice and needs a reason).
  double _expectedQty(Map<dynamic, dynamic> item) {
    return double.tryParse((item['qty'] ?? 0).toString()) ?? 0.0;
  }

  void _showEditItemReviewDialog(Map<String, dynamic> item) {
    final double invoiceQty = double.tryParse((item['qty'] ?? 0).toString()) ?? 0.0;
    final double targetQty = _expectedQty(item);
    final double currentQtyCounted = double.tryParse(item['qtyCounted']?.toString() ?? '0') ?? targetQty;
    final String itemCode = (item['itemCode'] ?? '').toString();
    final String itemName = (item['itemNameAr'] ?? item['itemName'] ?? 'صنف غير معروف').toString();
    final String location = (item['locationName'] ?? '').toString();
    final String side = (item['itemSide'] ?? '').toString();
    final String cartNumber = (item['cartNumber'] ?? '').toString().trim();

    String selectedStatus = (item['reviewStatus'] ?? '').toString().toUpperCase();
    if (selectedStatus.isEmpty || selectedStatus == 'PENDING') {
      selectedStatus = (currentQtyCounted == targetQty) ? 'COMPLETED' : 'SHORTAGE';
    }

    // Not counted yet: start empty so the reviewer has to count, not accept a pre-filled number
    final bool notCountedYet = (item['reviewStatus'] ?? 'PENDING').toString().toUpperCase() == 'PENDING' &&
        currentQtyCounted <= 0;
    final TextEditingController editQtyController = TextEditingController(
      text: notCountedYet
          ? ''
          : currentQtyCounted.toStringAsFixed((currentQtyCounted % 1 == 0) ? 0 : 2),
    );
    final TextEditingController notesController = TextEditingController(
      text: (item['notes'] ?? '').toString(),
    );

    final List<String> shortageReasons = [
      'عجز في الرف',
      'صنف تالف',
      'غير متوفر بالموقع',
      'خطأ في تجهيز المستودع',
      'أخرى',
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final double parsedQty = double.tryParse(editQtyController.text.trim()) ?? -1.0;
          final bool isMatched = parsedQty == targetQty;
          final bool isShortage = parsedQty >= 0 && parsedQty < targetQty;

          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'مراجعة وتطابق الصنف',
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(height: 10),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Item Title & Code
                    Text(
                      itemName,
                      style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'كود: $itemCode ${side.isNotEmpty ? " | الاتجاه: $side" : ""} ${location.isNotEmpty ? " | اللوكيشن: $location" : ""}',
                      style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 8),

                    // Cart Number Prominent Badge
                    if (cartNumber.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade400, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.shopping_cart_rounded, size: 16, color: Colors.grey.shade800),
                            const SizedBox(width: 6),
                            Text(
                              'رقم عربة التجهيز: $cartNumber',
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Document Target Quantity Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'الكمية المطلوبة بالفاتورة:',
                            style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            invoiceQty.toStringAsFixed(invoiceQty % 1 == 0 ? 0 : 2),
                            style: GoogleFonts.cairo(fontSize: 16, color: AppColors.textDark, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    if (item['cartQty'] != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'الكمية على العربة (من التجهيز):',
                              style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              (double.tryParse(item['cartQty'].toString()) ?? 0).toStringAsFixed(
                                  (double.tryParse(item['cartQty'].toString()) ?? 0) % 1 == 0 ? 0 : 2),
                              style: GoogleFonts.cairo(fontSize: 16, color: AppColors.textDark, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Quick Fill Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.green.shade800,
                              side: BorderSide(color: Colors.green.shade600),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                editQtyController.text = targetQty.toStringAsFixed(targetQty % 1 == 0 ? 0 : 2);
                                selectedStatus = 'COMPLETED';
                                notesController.clear();
                              });
                            },
                            icon: const Icon(Icons.check_circle_outline, size: 16),
                            label: Text(
                              'الكمية كاملة (${targetQty.toStringAsFixed(targetQty % 1 == 0 ? 0 : 2)})',
                              style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade800,
                              side: BorderSide(color: Colors.red.shade400),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                editQtyController.text = '0';
                                selectedStatus = 'SHORTAGE';
                                notesController.text = 'غير متوفر بالموقع';
                              });
                            },
                            icon: const Icon(Icons.remove_circle_outline, size: 16),
                            label: Text(
                              'غير متوفر (0)',
                              style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Reviewed Quantity Input
                    Text('الكمية المراجعة الفعلية:', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: editQtyController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: 'أدخل الكمية المراجعة...',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      onChanged: (val) {
                        final parsed = double.tryParse(val.trim());
                        setDialogState(() {
                          if (parsed != null) {
                            if (parsed == targetQty) {
                              selectedStatus = 'COMPLETED';
                            } else if (parsed < targetQty) {
                              selectedStatus = 'SHORTAGE';
                            } else {
                              selectedStatus = 'OTHER';
                              if (notesController.text.trim().isEmpty) {
                                notesController.text = 'زيادة بالكمية عن المطلوب بالفاتورة';
                              }
                            }
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),

                    // Dynamic Status Banner / Shortage Reason Prompt
                    if (isMatched) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.green.shade400),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_rounded, color: Colors.green.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'الكمية مطابقة لكمية الفاتورة (${_fmt(invoiceQty)} من ${_fmt(invoiceQty)})',
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (isShortage) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.orange.shade400),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: Colors.orange.shade900, size: 20),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'الكمية أقل من كمية الفاتورة (العجز: ${_fmt(targetQty - parsedQty)})، ويجب تحديد السبب',
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'اختر سبب النقص (إلزامي):',
                              style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade800),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: shortageReasons.map((reason) {
                                final bool isReasonSelected = notesController.text.trim() == reason;
                                return ChoiceChip(
                                  label: Text(
                                    reason,
                                    style: GoogleFonts.cairo(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isReasonSelected ? Colors.white : Colors.orange.shade900,
                                    ),
                                  ),
                                  selected: isReasonSelected,
                                  selectedColor: Colors.orange.shade700,
                                  backgroundColor: Colors.white,
                                  side: BorderSide(
                                    color: isReasonSelected ? Colors.orange.shade700 : Colors.orange.shade300,
                                  ),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  onSelected: (_) {
                                    setDialogState(() {
                                      notesController.text = reason;
                                      if (reason == 'صنف تالف') {
                                        selectedStatus = 'DAMAGED';
                                      } else {
                                        selectedStatus = 'SHORTAGE';
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Manual Status Selection Chips
                    Text('حالة الصنف المراجع:', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildStatusChoiceChip('مكتمل', 'COMPLETED', Colors.green, selectedStatus, (val) {
                          setDialogState(() => selectedStatus = val);
                        }),
                        _buildStatusChoiceChip('تالف', 'DAMAGED', Colors.red, selectedStatus, (val) {
                          setDialogState(() => selectedStatus = val);
                        }),
                        _buildStatusChoiceChip('ناقص', 'SHORTAGE', Colors.orange, selectedStatus, (val) {
                          setDialogState(() => selectedStatus = val);
                        }),
                        _buildStatusChoiceChip('أخرى', 'OTHER', Colors.red, selectedStatus, (val) {
                          setDialogState(() => selectedStatus = val);
                        }),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Notes Input
                    TextField(
                      controller: notesController,
                      style: GoogleFonts.cairo(fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'ملاحظات وسبب المراجعة',
                        labelStyle: GoogleFonts.cairo(fontSize: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('إلغاء', style: GoogleFonts.cairo(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    final String textVal = editQtyController.text.trim();
                    final double newQty = textVal.isEmpty ? 0.0 : (double.tryParse(textVal) ?? -1.0);
                    if (newQty < 0) {
                      _showSnackBar('الرجاء إدخال كمية صحيحة', isError: true);
                      return;
                    }
                    // Any difference from the invoice quantity needs a reason
                    if (newQty != targetQty && notesController.text.trim().isEmpty) {
                      _showSnackBar(
                        newQty < targetQty
                            ? 'الكمية أقل من كمية الفاتورة (${_fmt(targetQty)})، ويجب اختيار سبب النقص'
                            : 'الكمية أكبر من كمية الفاتورة (${_fmt(targetQty)})، ويجب كتابة السبب',
                        isError: true,
                      );
                      return;
                    }
                    Navigator.pop(context);
                    _saveItemReview(
                      item: item,
                      newQty: newQty,
                      reviewStatus: selectedStatus,
                      notes: notesController.text.trim(),
                    );
                  },
                  child: Text('حفظ المراجعة', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusChoiceChip(
    String label,
    String statusCode,
    Color color,
    String currentSelected,
    Function(String) onSelect,
  ) {
    final bool isSelected = currentSelected == statusCode;
    return ChoiceChip(
      label: Text(
        label,
        style: GoogleFonts.cairo(
          color: isSelected ? Colors.white : color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
      selected: isSelected,
      selectedColor: color,
      backgroundColor: color.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isSelected ? color : color.withOpacity(0.4)),
      ),
      onSelected: (_) => onSelect(statusCode),
    );
  }

  Map<String, dynamic>? _selectedSalesman;
  Map<String, dynamic>? _selectedDriver;

  void _completeInvoiceReview() {
    if (!_isInvoiceFullyPrepared) {
      _showSnackBar(
        'تعذّر الاعتماد: يوجد $_inPrepCount صنف لا يزال قيد التجهيز في المخزن.',
        isError: true,
      );
      return;
    }
    _showDispatchSheet();
  }

  void _showDispatchSheet() {
    List<dynamic> salesmen = [];
    List<dynamic> drivers = [];
    bool isLoadingLists = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (isLoadingLists) {
              Future.wait([
                _apiService.getDeliveryMen(),
                _apiService.getDrivers(),
              ]).then((results) {
                if (mounted) {
                  setModalState(() {
                    isLoadingLists = false;
                    if (results[0]['success'] == true) {
                      salesmen = results[0]['data'] ?? [];
                    }
                    if (results[1]['success'] == true) {
                      drivers = results[1]['data'] ?? [];
                    }
                  });
                }
              });
            }

            return Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                padding: const EdgeInsets.all(20),
                height: MediaQuery.of(context).size.height * 0.75,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إرسال إلى المندوب والسائق',
                          style: GoogleFonts.cairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    if (isLoadingLists)
                      const Expanded(child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
                    else ...[
                      // 1. Salesman Picker
                      Text(
                        '1. اختيار المندوب:',
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _showSearchablePicker(
                          context: context,
                          title: 'اختر المندوب',
                          items: salesmen,
                          nameKey: 'nameAr',
                          onSelect: (item) {
                            setModalState(() => _selectedSalesman = item);
                          },
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _selectedSalesman != null ? Colors.grey.shade100 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _selectedSalesman != null ? AppColors.primary : Colors.grey.shade300),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.person_outline_rounded, color: AppColors.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _selectedSalesman != null ? (_selectedSalesman!['nameAr'] ?? '') : 'اضغط للبحث واختيار المندوب...',
                                  style: GoogleFonts.cairo(
                                    fontWeight: _selectedSalesman != null ? FontWeight.bold : FontWeight.normal,
                                    fontSize: 14,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                              const Icon(Icons.search, color: Colors.grey),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. Driver Picker
                      Text(
                        '2. اختيار السائق:',
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _showSearchablePicker(
                          context: context,
                          title: 'اختر السائق',
                          items: drivers,
                          nameKey: 'displayName',
                          onSelect: (item) {
                            setModalState(() => _selectedDriver = item);
                          },
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _selectedDriver != null ? Colors.green.shade50 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _selectedDriver != null ? Colors.green : Colors.grey.shade300),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.local_shipping_outlined, color: AppColors.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _selectedDriver != null ? (_selectedDriver!['displayName'] ?? _selectedDriver!['driverName'] ?? '') : 'اضغط للبحث واختيار السائق...',
                                  style: GoogleFonts.cairo(
                                    fontWeight: _selectedDriver != null ? FontWeight.bold : FontWeight.normal,
                                    fontSize: 14,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                              const Icon(Icons.search, color: Colors.grey),
                            ],
                          ),
                        ),
                      ),

                      const Spacer(),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            _completeInvoiceReviewWithDispatch(
                              salesmanId: _selectedSalesman?['id'],
                              driverId: _selectedDriver?['id'],
                            );
                          },
                          child: Text(
                            'اعتماد وإرسال للمندوب والسائق',
                            style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSearchablePicker({
    required BuildContext context,
    required String title,
    required List<dynamic> items,
    required String nameKey,
    required Function(Map<String, dynamic>) onSelect,
  }) {
    final TextEditingController searchController = TextEditingController();
    List<dynamic> filtered = List.from(items);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setPickerState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                padding: const EdgeInsets.all(16),
                height: MediaQuery.of(context).size.height * 0.7,
                child: Column(
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchController,
                      style: GoogleFonts.cairo(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'بحث بالاسم، الكود، أو الهاتف...',
                        prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onChanged: (q) {
                        final val = q.trim().toLowerCase();
                        setPickerState(() {
                          if (val.isEmpty) {
                            filtered = List.from(items);
                          } else {
                            filtered = items.where((it) {
                              final name = (it[nameKey] ?? it['driverName'] ?? it['nameAr'] ?? '').toString().toLowerCase();
                              final veh = (it['vehicleNumber'] ?? '').toString().toLowerCase();
                              final phone = (it['phoneNumber'] ?? '').toString().toLowerCase();
                              return name.contains(val) || veh.contains(val) || phone.contains(val);
                            }).toList();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(child: Text('لا توجد نتائج مطابقة', style: GoogleFonts.cairo(color: Colors.grey)))
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, idx) {
                                final item = Map<String, dynamic>.from(filtered[idx]);
                                final String display = (item[nameKey] ?? item['driverName'] ?? item['nameAr'] ?? '').toString();
                                final String veh = (item['vehicleNumber'] ?? '').toString();
                                return ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFFF4F6F9),
                                    child: Icon(Icons.person, color: AppColors.primary),
                                  ),
                                  title: Text(display, style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: veh.isNotEmpty
                                      ? Text('سيارة: $veh', style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey))
                                      : null,
                                  onTap: () {
                                    onSelect(item);
                                    Navigator.pop(context);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _completeInvoiceReviewWithDispatch({int? salesmanId, int? driverId}) async {
    setState(() => _isSubmittingReview = true);
    final int invoiceId = int.tryParse(_invoiceData['id']?.toString() ?? '0') ?? 0;

    final response = await _apiService.updateInvoiceDelivery(
      invoiceId: invoiceId,
      salesmanDeliveryId: salesmanId,
      driverId: driverId,
      deliveryStatus: 'REVIEWED',
      deliveryNotes: 'تم المراجعة والاعتماد والتسليم للمندوب والسائق',
    );

    if (mounted) {
      setState(() => _isSubmittingReview = false);
      if (response['success'] == true) {
        _showSnackBar('تم اعتماد مراجعة الفاتورة وإرسالها للمندوب والسائق بنجاح');
        Navigator.pop(context, true);
      } else {
        _showSnackBar(response['message'] ?? 'فشل في إتمام مراجعة الفاتورة', isError: true);
      }
    }
  }

  void _openBarcodeScanner() {
    setState(() => _isScanning = true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.65,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'مسح باركود الصنف',
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textDark,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: MobileScanner(
                onDetect: (capture) {
                  final List<Barcode> barcodes = capture.barcodes;
                  for (final barcode in barcodes) {
                    final String? code = barcode.rawValue;
                    if (code != null && code.isNotEmpty) {
                      Navigator.pop(context);
                      setState(() {
                        _searchController.text = code;
                        _searchQuery = code;
                      });
                      final matched = _items.firstWhere(
                        (it) => (it['itemCode'] ?? '').toString() == code,
                        orElse: () => {},
                      );
                      if (matched.isNotEmpty) {
                        _showEditItemReviewDialog(matched);
                      } else {
                        _showSnackBar('لم يتم العثور على صنف بالباركود: $code', isError: true);
                      }
                      break;
                    }
                  }
                },
              ),
            ),
          ],
        ),
      ),
    ).then((_) {
      if (_isScanning) {
        setState(() => _isScanning = false);
      }
    });
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  bool _itemMatchesSection(Map<String, dynamic> item, String targetSection) {
    if (targetSection == 'ALL') return true;
    final loc = (item['locationName'] ?? item['location'] ?? '').toString();
    final sec = _extractSectionCode(loc);
    return sec == targetSection || loc.contains(targetSection);
  }

  List<String> get _availableSections {
    final Set<String> sections = {};
    for (var item in _tabItems) {
      final loc = (item['locationName'] ?? item['location'] ?? '').toString();
      final sec = _extractSectionCode(loc);
      if (sec.isNotEmpty && sec != 'بدون قطاع') {
        sections.add(sec);
      }
    }
    final list = sections.toList();
    list.sort();
    return list;
  }

  List<Map<String, dynamic>> get _filteredItems {
    final query = _searchQuery.trim().toLowerCase();
    return _tabItems.where((item) {
      final name = (item['itemNameAr'] ?? item['itemName'] ?? '').toString().toLowerCase();
      final code = (item['itemCode'] ?? '').toString().toLowerCase();
      final cart = (item['cartNumber'] ?? '').toString().toLowerCase();
      final loc = (item['locationName'] ?? '').toString().toLowerCase();

      final bool matchesQuery = query.isEmpty ||
          name.contains(query) ||
          code.contains(query) ||
          cart.contains(query) ||
          loc.contains(query);

      final bool matchesSection = _itemMatchesSection(item, _selectedLocationSection);

      return matchesQuery && matchesSection;
    }).toList();
  }

  Widget _buildItemsTab(int tab, String label, int count) {
    final bool isSelected = _itemsTab == tab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() {
          _itemsTab = tab;
          _selectedLocationSection = 'ALL';
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? AppColors.primary : Colors.grey.shade300),
          ),
          child: Text(
            '$label ($count)',
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionChip(String sectionKey, String label) {
    final bool isSelected = _selectedLocationSection == sectionKey;
    return Container(
      margin: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(
          label,
          style: GoogleFonts.cairo(
            color: isSelected ? Colors.white : AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        selected: isSelected,
        selectedColor: AppColors.primary,
        backgroundColor: Colors.white,
        side: BorderSide(
          color: isSelected ? AppColors.primary : Colors.grey.shade300,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        onSelected: (_) {
          setState(() {
            _selectedLocationSection = sectionKey;
          });
        },
      ),
    );
  }

  String _extractSectionCode(String location) {
    final loc = location.trim();
    if (loc.isEmpty) return 'بدون قطاع';

    // Direct check for main warehouse sector codes
    for (final code in ['222', '333', '444']) {
      if (loc.contains(code)) {
        return code;
      }
    }

    // 1. If location has hyphens, check the last part
    if (loc.contains('-')) {
      final parts = loc.split('-');
      final lastPart = parts.last.trim();
      final digitMatch = RegExp(r'\d{3}').firstMatch(lastPart);
      if (digitMatch != null) {
        return digitMatch.group(0)!;
      }
      if (lastPart.isNotEmpty) return lastPart;
    }

    // 2. Check if ends with 3 digits
    final endDigits = RegExp(r'(\d{3})$').firstMatch(loc);
    if (endDigits != null) {
      return endDigits.group(1)!;
    }

    // 3. Standalone 3-digit number (222, 333, 444)
    final anyThreeDigits = RegExp(r'\b\d{3}\b').allMatches(loc);
    if (anyThreeDigits.isNotEmpty) {
      return anyThreeDigits.last.group(0)!;
    }

    return loc;
  }

  bool _isItemPrepared(Map<String, dynamic> item) {
    final cart = (item['cartNumber'] ?? '').toString().trim();
    final status = (item['reviewStatus'] ?? '').toString().toUpperCase();
    return cart.isNotEmpty || (status.isNotEmpty && status != 'PENDING');
  }

  /// Nothing is left in the warehouse: every item of the invoice has been prepared.
  bool get _isInvoiceFullyPrepared {
    if (_items.isEmpty) return false;
    return _inPrepCount == 0 && _items.every((item) => _isItemPrepared(item));
  }

  @override
  Widget build(BuildContext context) {
    final String autoNum = (_invoiceData['autoNumber'] ?? '').toString();
    final String custName = (_invoiceData['customerName'] ?? 'عميل غير معروف').toString();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: AppColors.textDark),
        centerTitle: true,
        title: Text(
          'مراجعة أصناف الفاتورة',
          style: GoogleFonts.cairo(
            color: AppColors.textDark,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Banner Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'فاتورة مبيعات: #$autoNum',
                                  style: GoogleFonts.cairo(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'العميل: $custName',
                                  style: GoogleFonts.cairo(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_items.length} صنف',
                                style: GoogleFonts.cairo(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 200.ms).slideY(begin: -0.05, end: 0),

                      const SizedBox(height: 12),

                      // Items of this invoice that are still being prepared in the warehouse
                      if (!_isLoadingItems && _inPrepCount > 0) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.hourglass_top_rounded, color: Colors.orange.shade800, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'يوجد $_inPrepCount صنف لا يزال قيد التجهيز في المخزن. '
                                  'لن تُسجَّل الفاتورة «تمت المراجعة» إلا بعد اكتمال التجهيز ومراجعة جميع الأصناف.',
                                  style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Search & Barcode Scan Bar
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) => setState(() => _searchQuery = val),
                              style: GoogleFonts.cairo(fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'بحث باسم الصنف أو الباركود...',
                                prefixIcon: const Icon(Icons.search, color: AppColors.textLight),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _openBarcodeScanner,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.all(12),
                            ),
                            icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
                            tooltip: 'مسح الباركود للعد',
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Item tabs: to review | reviewed | in preparation
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            _buildItemsTab(_tabToReview, 'للمراجعة', _items.where((i) => !_isReviewedItem(i)).length),
                            const SizedBox(width: 8),
                            _buildItemsTab(_tabReviewed, 'تمت المراجعة', _items.where(_isReviewedItem).length),
                            const SizedBox(width: 8),
                            _buildItemsTab(_tabInPrep, 'قيد التجهيز', _inPrepItems.length),
                          ],
                        ),
                      ),

                      // Location filter chips (الكل | لوكيشن 222 | لوكيشن 333 ...)
                      if (_tabItems.isNotEmpty && _availableSections.isNotEmpty)
                        Container(
                          height: 38,
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _buildSectionChip('ALL', 'الكل (${_tabItems.length})'),
                              ..._availableSections.map((sec) {
                                final secItems = _tabItems.where((i) => _itemMatchesSection(i, sec)).toList();
                                final reviewedCount = secItems.where((i) {
                                  final status = (i['reviewStatus'] ?? '').toString().toUpperCase();
                                  return status == 'COMPLETED' || status == 'MATCHED';
                                }).length;
                                final isDone = reviewedCount == secItems.length && secItems.isNotEmpty;
                                return _buildSectionChip(
                                  sec,
                                  'لوكيشن $sec ($reviewedCount/${secItems.length})${isDone ? " ✅" : ""}',
                                );
                              }),
                            ],
                          ),
                        ),

                      // Items Table List (الكود | اسم الصنف | الاتجاه | اللوكيشن | الكمية والحالة)
                      _isLoadingItems
                          ? const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()))
                          : Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.01),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  // Table Headers Row
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(16),
                                        topRight: Radius.circular(16),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            'الكود',
                                            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textLight),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 6,
                                          child: Text(
                                            'اسم الصنف | العربة | اللوكيشن',
                                            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textLight),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 4,
                                          child: Text(
                                            'الكمية والمراجعة',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textLight),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Table Items List
                                  _filteredItems.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.all(24),
                                          child: Text(
                                            _itemsTab == _tabInPrep
                                                ? 'لا توجد أصناف قيد التجهيز'
                                                : _itemsTab == _tabReviewed
                                                    ? 'لا توجد أصناف تمت مراجعتها بعد'
                                                    : 'لا توجد أصناف بانتظار المراجعة',
                                            style: GoogleFonts.cairo(color: AppColors.textLight),
                                          ),
                                        )
                                      : ListView.separated(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          itemCount: _filteredItems.length,
                                          separatorBuilder: (context, index) => const Divider(height: 1),
                                          itemBuilder: (context, index) {
                                            final item = _filteredItems[index];
                                            final String itemCode = (item['itemCode'] ?? '').toString();
                                            final String itemName = (item['itemNameAr'] ?? item['itemName'] ?? 'صنف غير معروف').toString();
                                            final String location = (item['locationName'] ?? '').toString();
                                            final String side = (item['itemSide'] ?? '').toString();
                                            final String cartNumber = (item['cartNumber'] ?? '').toString().trim();
                                            final double qtyTarget = double.tryParse((item['qty'] ?? 0).toString()) ?? 0.0;
                                            final double qtyCounted = double.tryParse(item['qtyCounted']?.toString() ?? '0') ?? 0.0;
                                            final String status = (item['reviewStatus'] ?? 'PENDING').toString().toUpperCase();

                                            Color badgeColor;
                                            String statusLabel;
                                            if (status == 'COMPLETED' || status == 'MATCHED') {
                                              badgeColor = Colors.green;
                                              statusLabel = 'مكتمل';
                                            } else if (status == 'DAMAGED') {
                                              badgeColor = Colors.red;
                                              statusLabel = 'تالف';
                                            } else if (status == 'SHORTAGE') {
                                              badgeColor = Colors.orange;
                                              statusLabel = 'ناقص';
                                            } else if (status == 'OTHER') {
                                              badgeColor = Colors.red;
                                              statusLabel = 'أخرى';
                                            } else if (status == 'IN_PREP') {
                                              badgeColor = Colors.orange;
                                              statusLabel = 'قيد التجهيز';
                                            } else {
                                              badgeColor = Colors.grey;
                                              statusLabel = 'غير مراجع';
                                            }

                                            return InkWell(
                                              // An item still in preparation cannot be reviewed yet
                                              onTap: status == 'IN_PREP' ? null : () => _showEditItemReviewDialog(item),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                                color: index % 2 == 0 ? Colors.white : Colors.grey.shade50.withOpacity(0.5),
                                                child: Row(
                                                  children: [
                                                    // 1. Code (الكود)
                                                    Expanded(
                                                      flex: 3,
                                                      child: Text(
                                                        itemCode,
                                                        style: GoogleFonts.cairo(
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.w800,
                                                          color: AppColors.primary,
                                                        ),
                                                      ),
                                                    ),

                                                    // 2. Name, Cart Number, Side, Location
                                                    Expanded(
                                                      flex: 6,
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            itemName,
                                                            maxLines: 2,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: GoogleFonts.cairo(
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 13,
                                                              color: AppColors.textDark,
                                                            ),
                                                          ),
                                                          const SizedBox(height: 3),
                                                          Wrap(
                                                            spacing: 6,
                                                            runSpacing: 4,
                                                            children: [
                                                              // Cart Number Tag (صنف صنف)
                                                              if (cartNumber.isNotEmpty)
                                                                Container(
                                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                                  decoration: BoxDecoration(
                                                                    color: Colors.grey.shade100,
                                                                    borderRadius: BorderRadius.circular(6),
                                                                    border: Border.all(color: Colors.grey.shade400, width: 0.8),
                                                                  ),
                                                                  child: Row(
                                                                    mainAxisSize: MainAxisSize.min,
                                                                    children: [
                                                                      Icon(Icons.shopping_cart_outlined, size: 12, color: Colors.grey.shade800),
                                                                      const SizedBox(width: 3),
                                                                      Text(
                                                                        'عربة: $cartNumber',
                                                                        style: GoogleFonts.cairo(
                                                                          fontSize: 11,
                                                                          fontWeight: FontWeight.bold,
                                                                          color: Colors.grey.shade800,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                )
                                                              else
                                                                Container(
                                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                                  decoration: BoxDecoration(
                                                                    color: Colors.grey.shade100,
                                                                    borderRadius: BorderRadius.circular(6),
                                                                    border: Border.all(color: Colors.grey.shade300, width: 0.8),
                                                                  ),
                                                                  child: Text(
                                                                    'بدون عربة',
                                                                    style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade600),
                                                                  ),
                                                                ),
                                                              if (side.isNotEmpty)
                                                                Text(
                                                                  'اتجاه: $side',
                                                                  style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey.shade700),
                                                                ),
                                                              if (location.isNotEmpty)
                                                                Text(
                                                                  'موقع: $location',
                                                                  style: GoogleFonts.cairo(
                                                                    fontSize: 11,
                                                                    color: Colors.grey.shade700,
                                                                    fontWeight: FontWeight.w600,
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ),

                                                    // 3. Quantities & Status Badge
                                                    Expanded(
                                                      flex: 4,
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: badgeColor.withOpacity(0.08),
                                                          borderRadius: BorderRadius.circular(10),
                                                          border: Border.all(color: badgeColor.withOpacity(0.3)),
                                                        ),
                                                        child: Column(
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          children: [
                                                            Text(
                                                              'الفاتورة: ${qtyTarget.toStringAsFixed(qtyTarget % 1 == 0 ? 0 : 2)}',
                                                              style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade700),
                                                            ),
                                                            if (item['cartQty'] != null)
                                                              Text(
                                                                'على العربة: ${(double.tryParse(item['cartQty'].toString()) ?? 0).toStringAsFixed((double.tryParse(item['cartQty'].toString()) ?? 0) % 1 == 0 ? 0 : 2)}',
                                                                style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                                                              ),
                                                            Text(
                                                              'المراجع: ${status == 'PENDING' ? '—' : qtyCounted.toStringAsFixed(qtyCounted % 1 == 0 ? 0 : 2)}',
                                                              style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: badgeColor),
                                                            ),
                                                            const SizedBox(height: 2),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: badgeColor,
                                                                borderRadius: BorderRadius.circular(6),
                                                              ),
                                                              child: Text(
                                                                statusLabel,
                                                                style: GoogleFonts.cairo(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ],
                              ),
                            ),
                    ],
                  ),
                ),
              ),

              // Bottom Action Bar: "تم المراجعة"
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _isSubmittingReview ? null : _completeInvoiceReview,
                    child: _isSubmittingReview
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
                              const SizedBox(width: 8),
                              Text(
                                'تم المراجعة',
                                style: GoogleFonts.cairo(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
