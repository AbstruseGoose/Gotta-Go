/// Toilet avatar artwork.
///
/// Every avatar is drawn on a 100×100 canvas from four layers:
///   backdrop → toilet model (painted in the chosen colour) → add-on.
/// Model art uses the tokens {{body}}, {{shade}} and {{ink}} which are
/// replaced with the colour's fill, its darker shade and the outline colour.
/// Add-ons that sit on the toilet (seat covers, crowns) are drawn around the
/// origin and moved into place using each model's anchor points.
///
/// Item ids here must match public.avatar_items in the database.
library;

const ink = '#2B2F36';

class AvatarColor {
  const AvatarColor(this.body, this.shade);
  final String body;
  final String shade;
}

const avatarColors = <String, AvatarColor>{
  'white': AvatarColor('#F4F6F8', '#C3CCD6'),
  'sky': AvatarColor('#8EC9F0', '#5C9FCF'),
  'pink': AvatarColor('#F7A8C8', '#D7779E'),
  'mint': AvatarColor('#A6E3C8', '#6CBF9B'),
  'avocado': AvatarColor('#9AA83F', '#6E7A26'),
  'harvest_gold': AvatarColor('#E4A82A', '#B37C0C'),
  'seafoam': AvatarColor('#7FD1C1', '#4CAA98'),
  'midnight': AvatarColor('#3A4770', '#232C4A'),
};

/// Where add-ons attach on each model.
class ModelAnchors {
  const ModelAnchors({required this.seatX, required this.seatY, required this.seatScale,
      required this.topX, required this.topY});
  final double seatX, seatY, seatScale; // centre of the seat / hole
  final double topX, topY; // where a crown sits
}

const modelAnchors = <String, ModelAnchors>{
  'classic': ModelAnchors(seatX: 50, seatY: 57, seatScale: 1, topX: 50, topY: 18),
  'outhouse': ModelAnchors(seatX: 50, seatY: 86, seatScale: 0.9, topX: 50, topY: 14),
  'chamber_pot': ModelAnchors(seatX: 50, seatY: 55, seatScale: 1.15, topX: 50, topY: 44),
  'pull_chain': ModelAnchors(seatX: 50, seatY: 60, seatScale: 1, topX: 50, topY: 8),
  'deco': ModelAnchors(seatX: 50, seatY: 57, seatScale: 1, topX: 50, topY: 15),
  'roman': ModelAnchors(seatX: 34, seatY: 56, seatScale: 0.6, topX: 50, topY: 34),
  'space_age': ModelAnchors(seatX: 50, seatY: 59, seatScale: 1, topX: 50, topY: 22),
  'golden': ModelAnchors(seatX: 50, seatY: 57, seatScale: 1, topX: 50, topY: 18),
};

// ------------------------------------------------------------------ backdrops

const backdropArt = <String, String>{
  'tile': r'''
<rect width="100" height="100" fill="#EAF4F6"/>
<g stroke="#CFE2E6" stroke-width="1.2">
<path d="M0 12H100M0 26H100M0 40H100M0 54H100M0 68H100"/>
<path d="M12 0V12M37 0V12M62 0V12M87 0V12M25 12V26M50 12V26M75 12V26M12 26V40M37 26V40M62 26V40M87 26V40M25 40V54M50 40V54M75 40V54M12 54V68M37 54V68M62 54V68M87 54V68M25 68V80M50 68V80M75 68V80"/>
</g>
<rect x="0" y="80" width="100" height="20" fill="#B8C7CC"/>''',
  'night': r'''
<rect width="100" height="100" fill="#1D2A4A"/>
<circle cx="78" cy="20" r="9" fill="#F6E7A8"/><circle cx="82" cy="17" r="8" fill="#1D2A4A"/>
<g fill="#FFFFFF"><circle cx="15" cy="15" r="1.2"/><circle cx="32" cy="8" r="0.9"/><circle cx="58" cy="14" r="1.1"/><circle cx="9" cy="40" r="0.8"/><circle cx="90" cy="45" r="1"/><circle cx="24" cy="30" r="0.7"/></g>
<rect x="0" y="80" width="100" height="20" fill="#11192E"/>''',
  'truck_stop': r'''
<rect width="100" height="100" fill="#B7C29A"/>
<g stroke="#97A27A" stroke-width="1.2"><path d="M0 16H100M0 32H100M0 48H100M0 64H100"/><path d="M16 0V80M33 0V80M50 0V80M67 0V80M84 0V80"/></g>
<path d="M70 5L74 18L69 27L75 40" stroke="#6E7557" stroke-width="1" fill="none"/>
<path d="M8 50Q14 44 20 50T32 50" stroke="#3A6FB0" stroke-width="1.6" fill="none"/>
<path d="M80 60l6-5 3 6" stroke="#B03A3A" stroke-width="1.6" fill="none"/>
<ellipse cx="22" cy="74" rx="9" ry="3" fill="#8D8A5E" opacity="0.6"/>
<rect x="0" y="80" width="100" height="20" fill="#7D7B66"/>
<g fill="#5F5D4B"><circle cx="20" cy="88" r="1"/><circle cx="64" cy="93" r="1.3"/><circle cx="85" cy="86" r="0.9"/></g>''',
  'spa': r'''
<rect width="100" height="100" fill="#E3EEE4"/>
<g fill="#9DBF9F"><path d="M6 40Q14 20 10 4Q2 22 6 40Z"/><path d="M14 46Q26 30 30 14Q16 28 14 46Z"/><path d="M90 44Q84 24 92 8Q98 28 90 44Z"/></g>
<g stroke="#7FA582" stroke-width="1" fill="none"><path d="M6 40Q8 20 10 4"/><path d="M14 46Q22 30 30 14"/><path d="M90 44Q90 24 92 8"/></g>
<rect x="6" y="68" width="7" height="12" rx="1" fill="#FFF8EC" stroke="#D8CBB5" stroke-width="0.8"/><path d="M9.5 63Q12 66 9.5 68Q7 66 9.5 63Z" fill="#F5B841"/>
<rect x="86" y="70" width="7" height="10" rx="1" fill="#FFF8EC" stroke="#D8CBB5" stroke-width="0.8"/><path d="M89.5 65Q92 68 89.5 70Q87 68 89.5 65Z" fill="#F5B841"/>
<rect x="0" y="80" width="100" height="20" fill="#C9B79C"/>
<g stroke="#B29F82" stroke-width="1"><path d="M0 87H100M0 94H100"/></g>''',
  'wallpaper': r'''
<rect width="100" height="100" fill="#F6D9DF"/>
<g fill="#E58FA6">
<circle cx="12" cy="12" r="3.2"/><circle cx="37" cy="27" r="3.2"/><circle cx="62" cy="12" r="3.2"/><circle cx="87" cy="27" r="3.2"/>
<circle cx="12" cy="42" r="3.2"/><circle cx="62" cy="42" r="3.2"/><circle cx="37" cy="57" r="3.2"/><circle cx="87" cy="57" r="3.2"/><circle cx="12" cy="72" r="3.2"/><circle cx="62" cy="72" r="3.2"/>
</g>
<g fill="#7FB38A">
<ellipse cx="16" cy="16" rx="2.4" ry="1.2"/><ellipse cx="41" cy="31" rx="2.4" ry="1.2"/><ellipse cx="66" cy="16" rx="2.4" ry="1.2"/><ellipse cx="91" cy="31" rx="2.4" ry="1.2"/>
<ellipse cx="16" cy="46" rx="2.4" ry="1.2"/><ellipse cx="66" cy="46" rx="2.4" ry="1.2"/><ellipse cx="41" cy="61" rx="2.4" ry="1.2"/><ellipse cx="91" cy="61" rx="2.4" ry="1.2"/><ellipse cx="16" cy="76" rx="2.4" ry="1.2"/><ellipse cx="66" cy="76" rx="2.4" ry="1.2"/>
</g>
<g fill="#FCEFC7"><circle cx="12" cy="12" r="1"/><circle cx="37" cy="27" r="1"/><circle cx="62" cy="12" r="1"/><circle cx="87" cy="27" r="1"/><circle cx="12" cy="42" r="1"/><circle cx="62" cy="42" r="1"/><circle cx="37" cy="57" r="1"/><circle cx="87" cy="57" r="1"/><circle cx="12" cy="72" r="1"/><circle cx="62" cy="72" r="1"/></g>
<rect x="0" y="80" width="100" height="20" fill="#A7C4A0"/>
<g fill="#93B38C"><rect x="0" y="80" width="10" height="10"/><rect x="20" y="80" width="10" height="10"/><rect x="40" y="80" width="10" height="10"/><rect x="60" y="80" width="10" height="10"/><rect x="80" y="80" width="10" height="10"/><rect x="10" y="90" width="10" height="10"/><rect x="30" y="90" width="10" height="10"/><rect x="50" y="90" width="10" height="10"/><rect x="70" y="90" width="10" height="10"/><rect x="90" y="90" width="10" height="10"/></g>''',
  'carpeted': r'''
<rect width="100" height="100" fill="#C9772E"/>
<g stroke="#B5651F" stroke-width="3"><path d="M8 0V80M24 0V80M40 0V80M56 0V80M72 0V80M88 0V80"/></g>
<g stroke="#DD8E45" stroke-width="1"><path d="M16 0V80M32 0V80M48 0V80M64 0V80M80 0V80M96 0V80"/></g>
<rect x="0" y="74" width="100" height="26" fill="#8A5A2B"/>
<g stroke="#A8743F" stroke-width="1.6" stroke-linecap="round">
<path d="M3 78l1 -3M8 80l-1-4M13 77l2-3M18 81l-1-4M23 78l1-4M28 80l2-3M33 77l-1-4M38 81l1-4M43 78l-2-3M48 80l1-4M53 77l2-3M58 81l-1-4M63 78l1-4M68 80l-2-3M73 77l1-4M78 81l2-3M83 78l-1-4M88 80l1-4M93 77l2-3M98 81l-1-4"/>
<path d="M5 88l1-4M11 91l-1-4M16 87l2-3M21 92l-1-4M26 88l1-4M31 90l2-3M36 87l-1-4M41 91l1-4M46 88l-2-3M51 90l1-4M56 87l2-3M61 91l-1-4M66 88l1-4M71 90l-2-3M76 87l1-4M81 91l2-3M86 88l-1-4M91 90l1-4M96 87l2-3"/>
<path d="M3 98l1-4M9 99l-1-4M14 97l2-3M19 99l-1-4M24 98l1-4M29 99l2-3M34 97l-1-4M39 99l1-4M44 98l-2-3M49 99l1-4M54 97l2-3M59 99l-1-4M64 98l1-4M69 99l-2-3M74 97l1-4M79 99l2-3M84 98l-1-4M89 99l1-4M94 97l2-3"/>
</g>''',
  'throne_room': r'''
<rect width="100" height="100" fill="#5B1A2B"/>
<path d="M0 0H30Q22 30 28 80H0Z" fill="#9E1F3A"/><path d="M100 0H70Q78 30 72 80H100Z" fill="#9E1F3A"/>
<g stroke="#7A1530" stroke-width="1.5" fill="none"><path d="M8 0Q4 40 8 80M18 0Q12 40 18 80M92 0Q96 40 92 80M82 0Q88 40 82 80"/></g>
<path d="M0 0H100V8Q75 14 50 8Q25 14 0 8Z" fill="#D4AF37"/>
<g fill="#F3D774"><circle cx="50" cy="26" r="1.4"/><circle cx="40" cy="20" r="0.9"/><circle cx="60" cy="20" r="0.9"/></g>
<rect x="0" y="80" width="100" height="20" fill="#3B0F1B"/>
<rect x="26" y="80" width="48" height="20" fill="#B3263F"/><path d="M26 80H74" stroke="#D4AF37" stroke-width="1.5"/>''',
};

// --------------------------------------------------------------------- models

const _classicBowl = r'''
<ellipse cx="50" cy="91" rx="20" ry="3" fill="#000" opacity="0.15"/>
<path d="M24 57C24 70 34 77 39 80L36 90H64L61 80C66 77 76 70 76 57Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2" stroke-linejoin="round"/>
<path d="M30 64C34 72 40 76 44 78" stroke="#FFFFFF" stroke-width="2" opacity="0.55" fill="none" stroke-linecap="round"/>
<path d="M61 80C66 77 76 70 76 57H70C70 68 63 75 58 79Z" fill="{{shade}}" opacity="0.6"/>
<ellipse cx="50" cy="57" rx="27" ry="8.5" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<ellipse cx="50" cy="57" rx="18" ry="5" fill="#BFE6F5" stroke="{{ink}}" stroke-width="1.5"/>
<ellipse cx="46" cy="56" rx="6" ry="1.4" fill="#FFFFFF" opacity="0.7"/>''';

const modelArt = <String, String>{
  'classic': '''
<rect x="29" y="20" width="42" height="27" rx="5" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<rect x="27" y="17" width="46" height="7" rx="3" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<rect x="33" y="27" width="5" height="16" rx="2" fill="#FFFFFF" opacity="0.5"/>
<rect x="60" y="28" width="9" height="3.5" rx="1.5" fill="#B8C0C8" stroke="{{ink}}" stroke-width="1.2"/>
<rect x="44" y="46" width="12" height="6" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.5"/>
$_classicBowl''',

  'outhouse': r'''
<ellipse cx="50" cy="92" rx="30" ry="3" fill="#000" opacity="0.15"/>
<path d="M22 32L50 12L78 32Z" fill="#7A4E2D" stroke="{{ink}}" stroke-width="2" stroke-linejoin="round"/>
<rect x="26" y="30" width="48" height="61" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<g stroke="{{shade}}" stroke-width="1.6"><path d="M34 31V90M42 31V90M58 31V90M66 31V90"/></g>
<rect x="36" y="40" width="28" height="50" rx="1" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.8"/>
<circle cx="49" cy="50" r="6.5" fill="#2B2F36"/><circle cx="52.5" cy="48" r="5.6" fill="{{shade}}"/>
<path d="M38 56H62M38 76H62" stroke="{{ink}}" stroke-width="1.2" opacity="0.6"/>
<circle cx="59" cy="68" r="1.8" fill="#D9C07A" stroke="{{ink}}" stroke-width="1"/>
<path d="M18 33L50 10L82 33" stroke="#5A371C" stroke-width="3" fill="none" stroke-linecap="round"/>''',

  'chamber_pot': r'''
<ellipse cx="50" cy="91" rx="26" ry="3.5" fill="#000" opacity="0.15"/>
<path d="M72 60C88 60 88 76 72 76" stroke="{{ink}}" stroke-width="6" fill="none" stroke-linecap="round"/>
<path d="M72 60C88 60 88 76 72 76" stroke="{{body}}" stroke-width="3" fill="none" stroke-linecap="round"/>
<path d="M24 56C22 76 32 90 50 90C68 90 78 76 76 56Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2" stroke-linejoin="round"/>
<path d="M60 88C70 84 75 74 76 60H70C70 72 66 82 58 88Z" fill="{{shade}}" opacity="0.6"/>
<path d="M30 64C30 74 36 82 42 85" stroke="#FFFFFF" stroke-width="2" opacity="0.55" fill="none" stroke-linecap="round"/>
<path d="M30 70C40 74 60 74 70 70" stroke="#3E6FB5" stroke-width="2" fill="none"/>
<g fill="#3E6FB5"><circle cx="40" cy="76" r="1.6"/><circle cx="50" cy="78" r="1.6"/><circle cx="60" cy="76" r="1.6"/></g>
<ellipse cx="50" cy="55" rx="29" ry="7" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<ellipse cx="50" cy="55" rx="21" ry="4.2" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.4"/>''',

  'pull_chain': '''
<rect x="28" y="6" width="44" height="16" rx="2" fill="#6B3E1E" stroke="{{ink}}" stroke-width="2"/>
<rect x="31" y="9" width="38" height="10" rx="1" fill="#8A5530"/>
<path d="M46 22V47H54V22" fill="#C9A54A" stroke="{{ink}}" stroke-width="1.6"/>
<path d="M66 22V44" stroke="#C9A54A" stroke-width="1.4" stroke-dasharray="2 1.5"/>
<rect x="63.5" y="44" width="5" height="9" rx="2.5" fill="#F2EBDD" stroke="{{ink}}" stroke-width="1.4"/>
<path d="M24 60C24 73 34 80 39 83L36 91H64L61 83C66 80 76 73 76 60Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2" stroke-linejoin="round"/>
<path d="M61 83C66 80 76 73 76 60H70C70 71 63 78 58 82Z" fill="{{shade}}" opacity="0.6"/>
<path d="M30 67C34 75 40 79 44 81" stroke="#FFFFFF" stroke-width="2" opacity="0.55" fill="none" stroke-linecap="round"/>
<ellipse cx="50" cy="60" rx="27" ry="8.5" fill="#8A5530" stroke="{{ink}}" stroke-width="2"/>
<ellipse cx="50" cy="60" rx="18" ry="5" fill="#BFE6F5" stroke="{{ink}}" stroke-width="1.5"/>''',

  'deco': '''
<path d="M30 22H70V45H30Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<path d="M32 22V18H38V14H62V18H68V22Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2" stroke-linejoin="round"/>
<path d="M30 30H70M30 38H70" stroke="#D4AF37" stroke-width="2"/>
<path d="M44 14V22M50 14V22M56 14V22" stroke="#D4AF37" stroke-width="1.4"/>
<path d="M50 24L55 30L50 36L45 30Z" fill="#D4AF37" stroke="{{ink}}" stroke-width="1"/>
<rect x="44" y="45" width="12" height="6" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.5"/>
$_classicBowl
<path d="M36 88H64" stroke="#D4AF37" stroke-width="2.5"/>
<path d="M27 62C30 66 34 69 38 72M73 62C70 66 66 69 62 72" stroke="#D4AF37" stroke-width="1.6" fill="none"/>''',

  'roman': r'''
<ellipse cx="50" cy="92" rx="40" ry="3" fill="#000" opacity="0.15"/>
<rect x="18" y="36" width="10" height="44" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.6"/>
<rect x="72" y="36" width="10" height="44" fill="{{shade}}" stroke="{{ink}}" stroke-width="1.6"/>
<rect x="15" y="32" width="70" height="5" rx="1" fill="{{body}}" stroke="{{ink}}" stroke-width="1.6"/>
<path d="M21 40V76M25 40V76M75 40V76M79 40V76" stroke="{{body}}" stroke-width="1" opacity="0.7"/>
<rect x="8" y="50" width="84" height="12" rx="2" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<rect x="12" y="62" width="76" height="26" fill="{{shade}}" stroke="{{ink}}" stroke-width="2"/>
<path d="M14 70C30 66 50 74 86 68" stroke="#FFFFFF" stroke-width="1" opacity="0.5" fill="none"/>
<path d="M28 56A6 4 0 1 1 40 56L37 62H31Z" fill="#3A2E28"/>
<path d="M60 56A6 4 0 1 1 72 56L69 62H63Z" fill="#3A2E28"/>
<rect x="10" y="88" width="80" height="4" fill="{{body}}" stroke="{{ink}}" stroke-width="1.4"/>''',

  'space_age': r'''
<ellipse cx="50" cy="91" rx="22" ry="3" fill="#000" opacity="0.15"/>
<path d="M32 50C30 30 36 20 50 20C64 20 70 30 68 50Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<path d="M36 46C35 32 40 25 50 25C60 25 65 32 64 46Z" fill="{{shade}}" opacity="0.45"/>
<path d="M22 58C22 76 36 90 50 90C64 90 78 76 78 58Z" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<path d="M64 86C72 80 78 70 78 60H72C71 70 67 80 60 86Z" fill="{{shade}}" opacity="0.6"/>
<ellipse cx="50" cy="58" rx="28" ry="8" fill="{{body}}" stroke="{{ink}}" stroke-width="2"/>
<ellipse cx="50" cy="58" rx="19" ry="4.6" fill="#9FE4FF" stroke="{{ink}}" stroke-width="1.4"/>
<rect x="80" y="54" width="12" height="22" rx="3" fill="#2D3340" stroke="{{ink}}" stroke-width="1.4"/>
<circle cx="86" cy="59" r="1.8" fill="#39D98A"/><circle cx="86" cy="65" r="1.8" fill="#4FB3FF"/><circle cx="86" cy="71" r="1.8" fill="#FF6B6B"/>
<path d="M30 70H40M60 70H70" stroke="#4FB3FF" stroke-width="1.6" stroke-linecap="round"/>
<circle cx="50" cy="34" r="3" fill="#4FB3FF" stroke="{{ink}}" stroke-width="1"/>''',

  // Always gold, whatever colour is chosen.
  'golden': '''
<defs><linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFF1A8"/><stop offset="0.5" stop-color="#E7B923"/><stop offset="1" stop-color="#A9780C"/></linearGradient></defs>
<g>
<rect x="29" y="20" width="42" height="27" rx="5" fill="url(#gold)" stroke="#6B4C05" stroke-width="2"/>
<rect x="27" y="17" width="46" height="7" rx="3" fill="url(#gold)" stroke="#6B4C05" stroke-width="2"/>
<path d="M50 26L52 31H57L53 34L55 39L50 36L45 39L47 34L43 31H48Z" fill="#B3263F"/>
<rect x="44" y="46" width="12" height="6" fill="#C9961A" stroke="#6B4C05" stroke-width="1.5"/>
<ellipse cx="50" cy="91" rx="20" ry="3" fill="#000" opacity="0.15"/>
<path d="M24 57C24 70 34 77 39 80L36 90H64L61 80C66 77 76 70 76 57Z" fill="url(#gold)" stroke="#6B4C05" stroke-width="2" stroke-linejoin="round"/>
<ellipse cx="50" cy="57" rx="27" ry="8.5" fill="url(#gold)" stroke="#6B4C05" stroke-width="2"/>
<ellipse cx="50" cy="57" rx="18" ry="5" fill="#BFE6F5" stroke="#6B4C05" stroke-width="1.5"/>
</g>
<g fill="#FFFFFF">
<path d="M18 30l1.5 4 4 1.5-4 1.5-1.5 4-1.5-4-4-1.5 4-1.5z"/>
<path d="M82 66l1.2 3 3 1.2-3 1.2-1.2 3-1.2-3-3-1.2 3-1.2z"/>
<path d="M76 14l1 2.5 2.5 1-2.5 1-1 2.5-1-2.5-2.5-1 2.5-1z"/>
</g>''',
};

// -------------------------------------------------------------------- add-ons

/// Add-ons drawn at fixed spots on the canvas.
const addonArt = <String, String>{
  'none': '',
  'plunger': r'''
<g transform="rotate(14 86 70)">
<rect x="84.5" y="44" width="3.5" height="30" rx="1.5" fill="#B9874F" stroke="#2B2F36" stroke-width="1.2"/>
<path d="M78 82C78 74 82 72 86 72C90 72 94 74 94 82Z" fill="#D63B3B" stroke="#2B2F36" stroke-width="1.6"/>
</g>''',
  'tp_tower': r'''
<g stroke="#2B2F36" stroke-width="1.2">
<rect x="9" y="78" width="12" height="11" rx="2" fill="#FFFFFF"/><ellipse cx="15" cy="78" rx="6" ry="1.9" fill="#F2F2F2"/><ellipse cx="15" cy="78" rx="1.8" ry="0.7" fill="#C7B08B"/>
<rect x="9" y="67" width="12" height="11" rx="2" fill="#FFFFFF"/><ellipse cx="15" cy="67" rx="6" ry="1.9" fill="#F2F2F2"/><ellipse cx="15" cy="67" rx="1.8" ry="0.7" fill="#C7B08B"/>
<rect x="9" y="56" width="12" height="11" rx="2" fill="#FFFFFF"/><ellipse cx="15" cy="56" rx="6" ry="1.9" fill="#F2F2F2"/><ellipse cx="15" cy="56" rx="1.8" ry="0.7" fill="#C7B08B"/>
</g>''',
  'rubber_duck': r'''
<g stroke="#2B2F36" stroke-width="1.3">
<path d="M70 86C70 80 75 78 80 79C80 74 84 71 88 72C92 73 93 78 90 81C95 81 96 86 92 89C86 92 72 92 70 86Z" fill="#FFD43B"/>
<path d="M88 76L95 76.5L89 79Z" fill="#FF922B"/>
</g>
<circle cx="88" cy="75" r="1" fill="#2B2F36"/>''',
  'hall_monitor': r'''
<g transform="translate(83 37)">
<path d="M-4 -10L-8 4H-2Z M4 -10L8 4H2Z" fill="#3E6FB5" stroke="#2B2F36" stroke-width="1"/>
<circle cx="0" cy="4" r="8" fill="#D4AF37" stroke="#2B2F36" stroke-width="1.4"/>
<path d="M0 -0.5L1.6 2.8L5 3.2L2.5 5.6L3.1 9L0 7.3L-3.1 9L-2.5 5.6L-5 3.2L-1.6 2.8Z" fill="#FFF3B0"/>
</g>''',
};

/// Add-ons drawn around (0,0) and placed with the model's anchors.
const seatAddonArt = <String, String>{
  // Fluffy scalloped ring around the seat.
  'fuzzy_seat': r'''
<g fill="#F7A8E0" stroke="#C25FA6" stroke-width="1">
<ellipse cx="0" cy="0" rx="29" ry="10"/>
</g>
<g fill="#FBC6EC">
<circle cx="-27" cy="0" r="3.4"/><circle cx="-23" cy="-5" r="3.4"/><circle cx="-15" cy="-8.5" r="3.4"/><circle cx="-5" cy="-9.6" r="3.4"/><circle cx="5" cy="-9.6" r="3.4"/><circle cx="15" cy="-8.5" r="3.4"/><circle cx="23" cy="-5" r="3.4"/><circle cx="27" cy="0" r="3.4"/>
<circle cx="23" cy="5" r="3.4"/><circle cx="15" cy="8.5" r="3.4"/><circle cx="5" cy="9.6" r="3.4"/><circle cx="-5" cy="9.6" r="3.4"/><circle cx="-15" cy="8.5" r="3.4"/><circle cx="-23" cy="5" r="3.4"/>
</g>
<ellipse cx="0" cy="0" rx="17" ry="4.6" fill="#BFE6F5" stroke="#C25FA6" stroke-width="1"/>''',
};

const topAddonArt = <String, String>{
  'crown': r'''
<path d="M-12 0L-14 -14L-6 -7L0 -17L6 -7L14 -14L12 0Z" fill="#F2C230" stroke="#2B2F36" stroke-width="1.5" stroke-linejoin="round"/>
<rect x="-12" y="-2" width="24" height="4" rx="1" fill="#E0A800" stroke="#2B2F36" stroke-width="1.2"/>
<circle cx="0" cy="-17" r="1.8" fill="#E03C5A"/><circle cx="-14" cy="-14" r="1.4" fill="#3E8BE0"/><circle cx="14" cy="-14" r="1.4" fill="#3E8BE0"/>
<circle cx="0" cy="0" r="1.5" fill="#E03C5A"/>''',
};

/// Builds the full avatar SVG.
String composeAvatarSvg({
  required String model,
  required String color,
  required String addon,
  required String backdrop,
  bool withBackdrop = true,
}) {
  final c = avatarColors[color] ?? avatarColors['white']!;
  final m = modelArt.containsKey(model) ? model : 'classic';
  final anchors = modelAnchors[m]!;
  final body = modelArt[m]!
      .replaceAll('{{body}}', c.body)
      .replaceAll('{{shade}}', c.shade)
      .replaceAll('{{ink}}', ink);

  var extra = '';
  if (addonArt.containsKey(addon)) {
    extra = addonArt[addon]!;
  } else if (seatAddonArt.containsKey(addon)) {
    extra = '<g transform="translate(${anchors.seatX} ${anchors.seatY}) '
        'scale(${anchors.seatScale})">${seatAddonArt[addon]}</g>';
  } else if (topAddonArt.containsKey(addon)) {
    extra = '<g transform="translate(${anchors.topX} ${anchors.topY})">${topAddonArt[addon]}</g>';
  }

  final bg = withBackdrop ? (backdropArt[backdrop] ?? backdropArt['tile']!) : '';
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
      '$bg$body$extra</svg>';
}
