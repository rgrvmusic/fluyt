/*
 * The small C-library surface the Felucca shim still needs in a freestanding
 * build: snprintf for the row text, and a silent printf.
 *
 * The in-tree nolibc runtime supplies malloc/mem/math and the basic string
 * functions, and a unit has no console. Guarded by FLUYT_RELGUINIT, which the
 * Makefile defines only for the repico/redrum build.
 */

#if defined(FLUYT_RELGUINIT)

#include <cstdarg>
#include <cstddef>

extern "C" {

/* A unit has nowhere to print: silence any diagnostics. */
int printf(const char *, ...) {
  return 0;
}

/* Just enough of snprintf for the shim's row strings: %s, %d, %u, %zu, %x,
 * %c and %%. */
int snprintf(char *out, size_t cap, const char *fmt, ...) {
  static const char hex[] = "0123456789abcdef";
  size_t pos = 0;
  va_list ap;

  va_start(ap, fmt);
  for (; fmt != nullptr && *fmt != '\0'; ++fmt) {
    if (*fmt != '%') {
      if (pos + 1u < cap) out[pos] = *fmt;
      ++pos;
      continue;
    }
    ++fmt;
    if (*fmt == 'z' && fmt[1] == 'u') ++fmt;
    switch (*fmt) {
      case '%':
        if (pos + 1u < cap) out[pos] = '%';
        ++pos;
        break;
      case 'c': {
        const char c = (char)va_arg(ap, int);
        if (pos + 1u < cap) out[pos] = c;
        ++pos;
        break;
      }
      case 's': {
        const char *s = va_arg(ap, const char *);
        if (s == nullptr) s = "(null)";
        while (*s) {
          if (pos + 1u < cap) out[pos] = *s;
          ++pos;
          ++s;
        }
        break;
      }
      case 'd':
      case 'u': {
        char digits[12];
        size_t n = 0;
        int neg = 0;
        unsigned long v;
        if (*fmt == 'd') {
          const long sv = va_arg(ap, long);
          if (sv < 0) {
            neg = 1;
            v = (unsigned long)(-sv);
          } else {
            v = (unsigned long)sv;
          }
        } else {
          v = va_arg(ap, unsigned long);
        }
        do {
          digits[n++] = (char)('0' + (v % 10u));
          v /= 10u;
        } while (v && n < sizeof(digits));
        if (neg) digits[n++] = '-';
        while (n > 0) {
          if (pos + 1u < cap) out[pos] = digits[--n];
          ++pos;
        }
        break;
      }
      case 'x': {
        char digits[12];
        size_t n = 0;
        unsigned long v = va_arg(ap, unsigned long);
        do {
          digits[n++] = hex[v & 0xFu];
          v >>= 4;
        } while (v && n < sizeof(digits));
        while (n > 0) {
          if (pos + 1u < cap) out[pos] = digits[--n];
          ++pos;
        }
        break;
      }
      default:
        if (pos + 1u < cap) out[pos] = *fmt;
        ++pos;
        break;
    }
  }
  va_end(ap);
  if (cap > 0) out[pos < cap ? pos : cap - 1u] = '\0';
  return (int)pos;
}

}  // extern "C"

#endif  // FLUYT_RELGUINIT
