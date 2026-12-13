import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/font_size_provider.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../utils/user_session.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import 'login_screen.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  String _nameArabic = '';
  String _phone = '';
  String _email = '';
  String _governorate = '';
  String _city = '';
  String _fullAddress = '';
  String _evaluation = '';
  num _balance = 0;
  String? _locationLink;
  String _customerCode = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final storage = StorageService();
    final userData = await storage.getUserData();
    
    if (!mounted) return;
    
    if (userData != null) {
      setState(() {
        _nameArabic = userData['nameArabic'] ?? userData['nameAr'] ?? '';
        _phone = userData['phoneNumber'] ?? userData['phone'] ?? '';
        _email = userData['email'] ?? '';
        _governorate = userData['governorate'] ?? '';
        _city = userData['district'] ?? '';
        _city = userData['district'] ?? '';
        _fullAddress = userData['fullAddress'] ?? '';
        _evaluation = userData['evaluation'] ?? '';
        _balance = userData['balance'] ?? 0;
        _locationLink = userData['locationLink'];
        _customerCode = userData['code']?.toString() ?? '';
        
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        body: SafeArea(
          child: Column(
            children: [
              const BrandHeader(title: 'حسابي'),
              Expanded(
                child: _isLoading
                    ? const BrandLoadingList(count: 3, height: 140)
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        children: [
                          _buildProfileHeader(),
                          const SizedBox(height: 12),
                          _buildContactSection(),
                          const SizedBox(height: 12),
                          _buildAppSettings(),
                        ]
                            .animate(interval: 60.ms)
                            .fadeIn(duration: 250.ms)
                            .slideY(begin: 0.04, end: 0),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final String initial = _nameArabic.trim().isNotEmpty ? _nameArabic.trim().characters.first : '؟';
    final bool isCustomer = !UserSession.instance.canStockCount;
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: BrandColors.crimson08, borderRadius: BorderRadius.circular(22)),
            child: Text(initial,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
          ),
          const SizedBox(height: 10),
          Text(_nameArabic,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
          if (_customerCode.isNotEmpty) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => _copy(_customerCode),
              child: BrandChip('كود العميل: $_customerCode', tone: BrandTone.grey, icon: Icons.copy_rounded),
            ),
          ],
          if (isCustomer) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _statBox('الرصيد', '${brandMoney(_balance)} ج.م')),
                const SizedBox(width: 8),
                Expanded(
                  child: _statBox(
                    'التقييم',
                    _evaluation.isNotEmpty ? _evaluation : 'غير محدد',
                    trailing: _evaluation.isNotEmpty
                        ? const Icon(Icons.star_rounded, size: 16, color: BrandColors.gold)
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, {Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: BrandColors.background, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              ),
              if (trailing != null) ...[const SizedBox(width: 4), trailing],
            ],
          ),
        ],
      ),
    );
  }

  void _copy(String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم النسخ: $value'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.ink,
      ),
    );
  }

  Widget _divider() => Divider(height: 1, thickness: 1, color: BrandColors.line);

  Widget _buildContactSection() {
    final bool isCustomer = !UserSession.instance.canStockCount;
    final String address = [_governorate, _city].where((s) => s.trim().isNotEmpty).join(' · ');
    return BrandCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          _buildInfoRow(
            Icons.phone_iphone_rounded,
            'رقم الهاتف',
            _phone,
            ltr: true,
            trailing: _phone.isEmpty
                ? null
                : GestureDetector(
                    onTap: () => _copy(_phone),
                    child: Icon(Icons.copy_rounded, size: 18, color: BrandColors.ink40),
                  ),
          ),
          _divider(),
          _buildInfoRow(Icons.email_outlined, 'البريد الإلكتروني', _email.isNotEmpty ? _email : 'غير محدد'),
          if (isCustomer) ...[
            _divider(),
            _buildInfoRow(
              Icons.location_on_outlined,
              'العنوان',
              address.isNotEmpty ? address : 'غير محدد',
              sub: _fullAddress.isNotEmpty ? _fullAddress : null,
              onTap: _showEditLocationModal,
              trailing: const BrandChip('تعديل', tone: BrandTone.crimson),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAppSettings() {
    return AnimatedBuilder(
      animation: FontSizeProvider.instance,
      builder: (context, _) {
        final currentScale = FontSizeProvider.instance.scale;
        return BrandCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    const BrandIconBox(Icons.format_size_rounded, tone: BrandTone.grey, size: 36),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('حجم الخط',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: BrandColors.ink)),
                    ),
                    for (final preset in FontSizeProvider.presets) ...[
                      const SizedBox(width: 6),
                      _fontChip(preset.value, (currentScale - preset.value).abs() < 0.01),
                    ],
                  ],
                ),
              ),
              _divider(),
              _actionRow(Icons.logout_rounded, 'تسجيل الخروج', _logout, tone: BrandTone.grey),
              _divider(),
              _actionRow(Icons.delete_outline_rounded, 'حذف حسابي', _deleteAccount, danger: true),
            ],
          ),
        );
      },
    );
  }

  Widget _fontChip(double scale, bool selected) {
    final double size = scale < 0.95 ? 12 : (scale > 1.05 ? 17 : 14);
    return GestureDetector(
      onTap: () => FontSizeProvider.instance.setScale(scale),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? BrandColors.crimson : BrandColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        // Fixed size so the chip itself does not grow with the chosen scale.
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Text('أ',
              style: TextStyle(
                  fontSize: size, fontWeight: FontWeight.w800, color: selected ? Colors.white : BrandColors.ink60)),
        ),
      ),
    );
  }

  Widget _actionRow(IconData icon, String label, VoidCallback onTap, {BrandTone tone = BrandTone.crimson, bool danger = false}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            BrandIconBox(icon, tone: danger ? BrandTone.crimson : tone, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: danger ? BrandColors.crimson : BrandColors.ink)),
            ),
            Icon(Icons.chevron_left_rounded, color: BrandColors.ink40),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    String? sub,
    bool ltr = false,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          BrandIconBox(icon, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
                Text(value,
                    textDirection: ltr ? TextDirection.ltr : null,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: BrandColors.ink)),
                if (sub != null)
                  Text(sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: BrandColors.ink60, height: 1.4)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: row);
  }

  Future<bool?> _confirmSheet({
    required IconData icon,
    required String title,
    required String message,
    required String confirmText,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: BrandColors.ink.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 20),
              BrandIconBox(icon, size: 56),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              const SizedBox(height: 6),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: BrandColors.ink60, height: 1.6)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: BrandButton('إلغاء', secondary: true, onTap: () => Navigator.pop(context, false))),
                  const SizedBox(width: 10),
                  Expanded(child: BrandButton(confirmText, onTap: () => Navigator.pop(context, true))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await _confirmSheet(
      icon: Icons.logout_rounded,
      title: 'تسجيل الخروج',
      message: 'هل أنت متأكد من تسجيل الخروج؟',
      confirmText: 'تسجيل الخروج',
    );

    if (confirm == true) {
      final storage = StorageService();
      await storage.clearAll();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await _confirmSheet(
      icon: Icons.delete_forever_rounded,
      title: 'حذف الحساب',
      message: 'سيتم حذف جميع معلوماتك من على التطبيق',
      confirmText: 'حذف',
    );

    if (confirm == true) {
      final storage = StorageService();
      await storage.clearAll();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showEditLocationModal() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditLocationScreen(
          initialGovernorate: _governorate,
          initialCity: _city,
          initialAddress: _fullAddress,
          initialLocationLink: _locationLink ?? '',
          onUpdate: (gov, city, addr, link) async {
            setState(() {
              _governorate = gov;
              _city = city;
              _fullAddress = addr;
              _locationLink = link;
            });
            final storage = StorageService();
            final userData = await storage.getUserData() ?? {};
            userData['governorate'] = gov;
            userData['district'] = city;
            userData['fullAddress'] = addr;
            userData['locationLink'] = link;
            await storage.saveUserData(userData);
          },
        ),
      ),
    );
  }
}

class EditLocationScreen extends StatefulWidget {
  final String initialGovernorate;
  final String initialCity;
  final String initialAddress;
  final String initialLocationLink;
  final Function(String, String, String, String) onUpdate;

  const EditLocationScreen({
    super.key,
    required this.initialGovernorate,
    required this.initialCity,
    required this.initialAddress,
    required this.initialLocationLink,
    required this.onUpdate,
  });

  @override
  State<EditLocationScreen> createState() => _EditLocationScreenState();
}

class _EditLocationScreenState extends State<EditLocationScreen> {
  late TextEditingController _govController;
  late TextEditingController _cityController;
  late TextEditingController _addrController;
  late TextEditingController _linkController;
  final TextEditingController _searchController = TextEditingController();
  final String _googleMapsApiKey = 'AIzaSyA8NdDD7cUCWx_OIvDi0A8EApwA2Bll_sg';
  final ApiService _apiService = ApiService();
  bool _isLoading = false;
  
  GoogleMapController? _mapController;
  LatLng _selectedLocation = const LatLng(30.0444, 31.2357);

  @override
  void initState() {
    super.initState();
    _govController = TextEditingController(text: widget.initialGovernorate);
    _cityController = TextEditingController(text: widget.initialCity);
    _addrController = TextEditingController(text: widget.initialAddress);
    _linkController = TextEditingController(text: widget.initialLocationLink);
    
    // Parse initial lat/lng from link if possible
    if (_linkController.text.isNotEmpty && _linkController.text.contains('?q=')) {
      try {
        final coordsStr = _linkController.text.split('?q=')[1].split(',');
        if (coordsStr.length >= 2) {
          final lat = double.tryParse(coordsStr[0]);
          final lng = double.tryParse(coordsStr[1]);
          if (lat != null && lng != null) {
            _selectedLocation = LatLng(lat, lng);
          }
        }
      } catch (e) {
        debugPrint('Parse initial link error: $e');
      }
    }
    _requestPermission();
  }
  
  Future<void> _requestPermission() async {
    await Permission.locationWhenInUse.request();
  }

  @override
  void dispose() {
    _govController.dispose();
    _cityController.dispose();
    _addrController.dispose();
    _linkController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _onCameraIdle() {
    _getAddressFromLatLng(_selectedLocation.latitude, _selectedLocation.longitude);
  }

  Future<void> _getAddressFromLatLng(double lat, double lng) async {
    final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/geocode/json?latlng=$lat,$lng&key=$_googleMapsApiKey&language=ar');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && (data['results'] as List).isNotEmpty) {
          final result = data['results'][0];
          final addressComponents = result['address_components'] as List;

          String gov = '';
          String dist = '';
          String fullAddr = result['formatted_address'] ?? '';

          for (var comp in addressComponents) {
            final types = comp['types'] as List;
            if (types.contains('administrative_area_level_1')) {
              gov = comp['long_name'];
            }
            if (types.contains('locality') ||
                types.contains('sublocality') ||
                types.contains('administrative_area_level_2')) {
              if (dist.isEmpty) dist = comp['long_name'];
            }
          }

          if (mounted) {
            setState(() {
              _govController.text = gov.isNotEmpty ? gov : _govController.text;
              _cityController.text = dist;
              _addrController.text = fullAddr;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Geocoding error: $e');
    }
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/geocode/json?address=${Uri.encodeComponent(query)}&key=$_googleMapsApiKey&language=ar');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && (data['results'] as List).isNotEmpty) {
          final loc = data['results'][0]['geometry']['location'];
          final lat = loc['lat'];
          final lng = loc['lng'];
          
          if (_mapController != null) {
             _mapController!.animateCamera(CameraUpdate.newLatLngZoom(LatLng(lat, lng), 16));
             FocusScope.of(context).unfocus();
          }
        }
      }
    } catch (e) {
      debugPrint('Search Geocoding error: $e');
    }
  }

  Future<void> _updateLocation() async {
    setState(() => _isLoading = true);
    
    final result = await _apiService.editLocation(
      locationLink: _linkController.text,
      governorate: _govController.text,
      district: _cityController.text,
      fullAddress: _addrController.text,
    );
    
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      widget.onUpdate(
        _govController.text,
        _cityController.text,
        _addrController.text,
        _linkController.text,
      );
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'تم التحديث بنجاح'),
          backgroundColor: BrandColors.ink,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'فشل التحديث'),
          backgroundColor: BrandColors.crimson,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String place = [_govController.text, _cityController.text].where((s) => s.trim().isNotEmpty).join(' · ');
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        body: Column(
          children: [
            // Map with fixed center pin and floating search bar
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  GoogleMap(
                    onMapCreated: _onMapCreated,
                    initialCameraPosition: CameraPosition(target: _selectedLocation, zoom: 12),
                    onCameraMove: (position) {
                      _selectedLocation = position.target;
                      final link = 'https://maps.google.com/?q=${_selectedLocation.latitude},${_selectedLocation.longitude}';
                      if (_linkController.text != link) {
                        _linkController.text = link;
                      }
                    },
                    onCameraIdle: _onCameraIdle,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: true,
                    compassEnabled: false,
                    zoomControlsEnabled: false,
                    padding: const EdgeInsets.only(top: 80),
                  ),
                  IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: BrandColors.ink, borderRadius: BorderRadius.circular(8)),
                          child: const Text('موقع التوصيل',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(height: 4),
                        const Icon(Icons.location_on_rounded, size: 44, color: BrandColors.crimson),
                        const SizedBox(height: 70), // keep the pin tip on the map center
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            BrandTile(
                              onTap: () => Navigator.pop(context),
                              child: const Icon(Icons.arrow_forward_ios_rounded, size: 18, color: BrandColors.ink),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: BrandColors.softShadow,
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: _searchLocation,
                                  style: const TextStyle(fontSize: 14, color: BrandColors.ink),
                                  decoration: InputDecoration(
                                    hintText: 'ابحث عن مكان',
                                    hintStyle: TextStyle(color: BrandColors.ink40, fontSize: 14),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                    prefixIcon: const Icon(Icons.search_rounded, color: BrandColors.crimson, size: 20),
                                    suffixIcon: IconButton(
                                      icon: Icon(Icons.close_rounded, color: BrandColors.ink40, size: 18),
                                      onPressed: () => _searchController.clear(),
                                    ),
                                  ),
                                ),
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

            // Address panel
            BrandBottomPanel(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(color: BrandColors.ink.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const BrandIconBox(Icons.location_on_outlined, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _addrController.text.isNotEmpty ? _addrController.text : 'حرّك الخريطة لتحديد الموقع',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: BrandColors.ink),
                                ),
                                if (place.isNotEmpty)
                                  Text(place, style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text('اسحب الخريطة لتحديد موقعك بدقة، أو اضغط زر الموقع الحالي.',
                          style: TextStyle(fontSize: 12, color: BrandColors.ink60, height: 1.6)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildTextField('المحافظة', _govController)),
                          const SizedBox(width: 10),
                          Expanded(child: _buildTextField('المنطقة', _cityController)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildTextField('العنوان بالكامل', _addrController, maxLines: 2),
                      const SizedBox(height: 14),
                      BrandButton(
                        'تأكيد الموقع',
                        icon: Icons.check_rounded,
                        loading: _isLoading,
                        onTap: _updateLocation,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, {int maxLines = 1}) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c, width: 1.2),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BrandColors.ink80)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 14, color: BrandColors.ink),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: BrandColors.background,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: border(Colors.transparent),
            enabledBorder: border(Colors.transparent),
            focusedBorder: border(BrandColors.crimson),
          ),
        ),
      ],
    );
  }
}
