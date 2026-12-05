#slots 0,1
# MEMORY moves the strings (and the descriptors in variables and arrays) up and down
wait 150
type a$="hello":b$=a$+" there":dim c$(3):c$(2)=b$+"!"|
type h=himem:memory h-5000:print himem;a$;b$;c$(2)|
type memory h:print himem;a$;b$;c$(2)|
type memory h-1:b$=b$+b$:memory h:print himem;b$;c$(2)|
wait 30
text2
