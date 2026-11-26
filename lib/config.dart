/// Website / API address. Empty until the domain is live; then set it to e.g.
/// 'https://www.example.com' and question figures ([image:id]) load from
/// `$apiBaseUrl/api/images/<id>`, the same endpoint the website uses.
const apiBaseUrl = '';

String? imageUrlFor(String id) => apiBaseUrl.isEmpty ? null : '$apiBaseUrl/api/images/$id';
