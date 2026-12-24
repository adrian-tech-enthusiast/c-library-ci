/**
 * These stand in the section with a link: RFC 1001, RFC 1002, RFC 1003, RFC 1004,
 * RFC 1005, RFC 1006, RFC 1007, RFC 1008, RFC 1009 and RFC 1010.
 */
int found_source;

/**
 * These have no link: RFC 1101 in a row, RFC 1102 and RFC 1103 in an item, and
 * RFC 1104 in a paragraph.
 */
int source_without_a_link;

/**
 * These stand in another place of the README: RFC 1201 before the section, RFC 1202
 * and RFC 1203 behind it, RFC 1204 in its code, and RFC 1205 below another title.
 */
int source_in_another_place;

/**
 * These are missing, and each is written in another way: RFCs 1301, RFC1302,
 * RFC-1303, (RFC 1304), and RFC
 * 1305, which is cut. RFC 1306 stands behind it. A part of a number is another
 * one: RFC 100.
 */
int missing_source;

/**
 * FIPS 180-4, FIPS 186 and ISO 8601 are found. FIPS PUB 140-3 says more than what
 * stands there. These are missing: FIPS
 * PUB 141, ISO/IEC 10646-1:2000, ISO/TS 18661 and ISO/IEC TR 24731.
 * C itself is left out: ISO/IEC 9899:2011 and ISO 9899-1.
 */
int source_of_another_organization;

/**
 * No source: MY_RFC 1401, XRFC 1402, RFC 1403a, RFC 1404_2, rfc 1405, RFC number 7, XRFC
 * 1406.
 */
int no_source;

/**
 * Found: https://arxiv.org/abs/1412.6980v9 and http://www.arxiv.org/abs/1706.03762.
 * Missing: http://arxiv.org/abs/math.GT/0309136.
 * Found: https://doi.org/10.1016/S0893-6080(05)80023-1, and
 * https://dx.doi.org/10.1000/170. Missing: "https://doi.org/10.1000/181",
 * (https://dx.doi.org/10.1000/182). (See https://doi.org/10.1000/s(83).)
 * It has a longer name there: https://doi.org/10.1000/184.
 */
int paper;

// The first place counts, so RFC 1101 is told once. This one is new: RFC
// 1501, and the next one is in a text.
const char *text = "RFC 1502";

/*
RFC
1503 stands on lines without a star.
*/

/**
 * The same paper has two addresses. Found: https://arxiv.org/pdf/1412.6980v9 and
 * https://arxiv.org/abs/2001.00002. Missing: https://arxiv.org/pdf/2001.00001.pdf.
 */
int paper_as_a_file;

/**
 * An RFC as an address alone. Found: https://www.rfc-editor.org/rfc/rfc1001.html and
 * RFC 1011. Missing: https://www.rfc-editor.org/rfc/rfc1601,
 * (https://datatracker.ietf.org/doc/html/rfc1602#section-2), and two in one line:
 * http://tools.ietf.org/html/rfc1603|http://tools.ietf.org/html/rfc1604.
 * No RFC: https://example.org/rfcs/1605, https://example.org/rfc1606a,
 * https://example.org/my-rfc1607 and /rfc/rfc1608.
 */
int address_of_a_standard;
