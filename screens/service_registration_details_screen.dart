import 'package:flutter/material.dart';
import '../theme/runtime_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Collects service information and publishes a visibly identified TEST listing.
/// The server requires a tester allowlist; no subscription or payment is activated.
class ServiceRegistrationDetailsScreen extends StatefulWidget {
  final String serviceTypeId;
  final String serviceName;

  const ServiceRegistrationDetailsScreen({
    super.key,
    required this.serviceTypeId,
    required this.serviceName,
  });

  @override
  State<ServiceRegistrationDetailsScreen> createState() =>
      _ServiceRegistrationDetailsScreenState();
}

class _ServiceRegistrationDetailsScreenState
    extends State<ServiceRegistrationDetailsScreen> {
  static const purple = Color(0xFF9B35F5);
  static const muted = Color(0xFFC9B7D9);
  final _formKey = GlobalKey<FormState>();
  final _provider = TextEditingController();
  final _title = TextEditingController();
  final _short = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _country = TextEditingController(text: 'India');
  final _price = TextEditingController();
  final _priceUnit = TextEditingController(text: 'project');
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _website = TextEditingController();
  final _image = TextEditingController();
  final _specs = TextEditingController();
  String _availability = 'available';
  bool _negotiable = false;
  bool _contactConsent = false;
  bool _saving = false;
  String? _error;
  String? _savedListingId;

  @override
  void dispose() {
    for (final c in [
      _provider, _title, _short, _description, _city, _state, _country,
      _price, _priceUnit, _email, _phone, _website, _image, _specs,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) => (value?.trim().isEmpty ?? true)
      ? 'This field is required.' : null;

  String? _url(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    return uri != null && ['https', 'http'].contains(uri.scheme) && uri.host.isNotEmpty
        ? null : 'Enter a complete https:// URL.';
  }

  Future<void> _saveService() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      setState(() => _error = 'Please sign in again to save your service details.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final price = _price.text.trim().isEmpty
          ? null : double.parse(_price.text.trim());
      final payload = <String, dynamic>{
        'service_type_id': widget.serviceTypeId,
        // created_by is assigned from auth.uid() by the database default.
        'provider_name': _provider.text.trim(),
        'service_title': _title.text.trim(),
        'short_description': _short.text.trim(),
        'description': _description.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'country': _country.text.trim(),
        'price_amount': price,
        'price_unit': _priceUnit.text.trim(),
        'currency_code': 'INR',
        'price_negotiable': _negotiable,
        'public_contact_consent': _contactConsent,
        'availability_status': _availability,
        'contact_email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'contact_phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'website_url': _website.text.trim().isEmpty ? null : _website.text.trim(),
        'image_url': _image.text.trim().isEmpty ? null : _image.text.trim(),
        'service_specs': <String, dynamic>{
          'additional_details': _specs.text.trim(),
        },
      };
      final client = Supabase.instance.client;
      // No direct browser table writes. The RPC sets created_by from auth.uid(),
      // checks the tester allowlist, and never creates paid subscriptions.
      final raw = await client.rpc('cine_save_test_service_listing', params: {
        'p_payload': payload,
        'p_listing_id': _savedListingId,
      });
      final row = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() => _savedListingId = row['id'].toString());
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF21182D),
          title: const Text('Service details saved!',
              style: TextStyle(color: Colors.white)),
          content: const Text(
            'Your service is now visible in Explore Services as a test listing. '
            'No paid subscription has been activated.',
            style: TextStyle(color: muted),
          ),
          actions: [TextButton(onPressed: () {
            Navigator.pop(ctx);
            Navigator.pop(context, true);
          }, child: const Text('View in Explore Services'))],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          'Unable to save this service. Ensure your account is enabled for registration testing and try again.');
      debugPrint('Service registration save failed (${e.runtimeType}): $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B0910),
    appBar: AppBar(
      title: const Text('Register Your Service'),
      foregroundColor: Colors.white,
      backgroundColor: const Color(0xFF15101B),
    ),
    body: SafeArea(child: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          const Text('Build your Service Profile',
              style: TextStyle(color: Colors.white, fontSize: 23,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(widget.serviceName, style: const TextStyle(
              color: Color(0xFFD2A3FF), fontSize: 16)),
          const SizedBox(height: 8),
          const SizedBox(height: 20),
          _section('Business & Service', Icons.storefront_outlined),
          _field(_provider, 'Provider / Business name', isRequired: true),
          _field(_title, 'Service listing title', isRequired: true),
          _field(_short, 'Short description', isRequired: true, maxLines: 2, maxLength: 250),
          _field(_description, 'Detailed service description', isRequired: true, maxLines: 5),
          const SizedBox(height: 12),
          _section('Service Location', Icons.location_on_outlined),
          _field(_city, 'City', isRequired: true),
          _field(_state, 'State', isRequired: true),
          _field(_country, 'Country', isRequired: true),
          const SizedBox(height: 12),
          _section('Pricing & Availability', Icons.currency_rupee_outlined),
          _field(_price, 'Service price (INR) — optional',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                final amount = double.tryParse(value.trim());
                return amount == null || !amount.isFinite || amount < 0
                    ? 'Enter a valid non-negative amount.' : null;
              }),
          _field(_priceUnit, 'Price unit (project, hour, day, person...)', isRequired: true),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            activeColor: purple,
            title: const Text('Price negotiable', style: TextStyle(color: Colors.white)),
            value: _negotiable,
            onChanged: (v) => setState(() => _negotiable = v),
          ),
          DropdownButtonFormField<String>(
            value: _availability,
            dropdownColor:RuntimeTheme.dropdownSurface(context,const Color(0xFF21182D)),
            iconEnabledColor:RuntimeTheme.dropdownArrow(context),
            style:RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white)),
            decoration: _decoration('Availability'),
            items: const [
              DropdownMenuItem(value: 'available', child: Text('Available')),
              DropdownMenuItem(value: 'busy', child: Text('Busy')),
              DropdownMenuItem(value: 'on_request', child: Text('On request')),
            ],
            onChanged: (v) => setState(() => _availability = v ?? 'available'),
          ),
          const SizedBox(height: 18),
          _section('Contact & Media', Icons.contact_mail_outlined),
          _field(_email, 'Business email (optional)',
              keyboardType: TextInputType.emailAddress,
              validator: (s) => (s != null && s.trim().isNotEmpty &&
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim()))
                  ? 'Enter a valid email.' : null),
          _field(_phone, 'Business phone (optional)', keyboardType: TextInputType.phone),
          _field(_website, 'Website URL (optional)', validator: _url),
          _field(_image, 'Cover image URL (optional)', validator: _url),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: purple,
            value: _contactConsent,
            onChanged: (v) => setState(() => _contactConsent = v ?? false),
            title: const Text('I agree to show my business contact details publicly after approval',
                style: TextStyle(color: Colors.white, fontSize: 13)),
          ),
          const SizedBox(height: 8),
          _section('Service Specifications', Icons.tune_outlined),
          _field(_specs, 'Equipment, capabilities, team size, deliverables, etc.',
              maxLines: 4),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFFFA2A2))),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _saveService,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Saving…' :
                (_savedListingId == null ? 'Save Service' : 'Update Service')),
            style: FilledButton.styleFrom(
              backgroundColor: purple,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
            ),
          ),
        ],
      ),
    )),
  );

  Widget _section(String name, IconData icon) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(children: [
      Icon(icon, color: const Color(0xFFBD8BFF), size: 22),
      const SizedBox(width: 9),
      Expanded(child: Text(name, style: const TextStyle(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800))),
    ]),
  );

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    labelStyle:RuntimeTheme.uiTypography(context,'label','fieldLabel',const TextStyle(color:muted)),
    filled: true,
    fillColor:RuntimeTheme.uiPaint(context,const Color(0xFF20152C),'fieldBackground'),
    enabledBorder: OutlineInputBorder(
      borderSide:BorderSide(color:RuntimeTheme.uiPaint(context,const Color(0xFF4E326E),'fieldBorder')),
      borderRadius: BorderRadius.circular(12),
    ),
    focusedBorder: OutlineInputBorder(
      borderSide:BorderSide(color:RuntimeTheme.uiPaint(context,purple,'fieldFocus'),width:1.5),
      borderRadius: BorderRadius.circular(12),
    ),
    errorBorder: OutlineInputBorder(
      borderSide: const BorderSide(color: Colors.redAccent),
      borderRadius: BorderRadius.circular(12),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderSide: const BorderSide(color: Colors.redAccent),
      borderRadius: BorderRadius.circular(12),
    ),
  );

  Widget _field(TextEditingController controller, String name, {
    bool isRequired = false,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextFormField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      style:RuntimeTheme.uiTypography(context,'input','fieldText',const TextStyle(color:Colors.white)),
      keyboardType: keyboardType,
      decoration: _decoration(isRequired ? '$name *' : name),
      validator: validator ?? (isRequired ? _required : null),
    ),
  );
}
