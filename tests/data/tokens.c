#define ONE 1 // On the same line.
  # define TWO \
  2 + \
  0
	#undef ONE
int first = 0; # no line that starts with it
/* One. */ int second /* Two. */ = 1; /**/ /*/ Three. */ // Four. /* Five.
/* Six
 * and "seven".
 */ int third; /* Eight
*/ #define
double numbers[] = {1e+3, .5e-3, 0x1p-2, 0x1F, 1.5f, 2UL, 1+2, x.y, 3..4};
char marks[] = {'"', '\'', '\\', '//', "/* no note */ // \" '", ""};
char *long_text = "one \
#two \\\
three"; int after;
a<<=b>>=c...d->e++f--g<<h>>i<=j>=k==l!=m&&n||o;
a+=b-=c*=d/=e%=f&=g|=h^=i=j+k-l*m/n%o&p|q^r~s!t?u:v,w;
a+++b---c>>>=d....e<-f(g)[h]{i}@$`;
_word Word9 9word;
char *open = "never ends \\
char other = 'never ends
int last; /* never ends
"on one line" 'x
