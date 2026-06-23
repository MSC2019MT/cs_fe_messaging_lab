// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:html' as html;

void downloadProtocolText(String text, String fileName) {
  final bytes = utf8.encode(text);
  final blob = html.Blob(<Object>[bytes], 'text/plain;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = fileName
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
