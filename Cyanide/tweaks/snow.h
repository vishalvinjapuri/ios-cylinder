//
//  snow.h
//  Cyanide
//
//  Snow: snow falls over the home screen. One particle layer that Core
//  Animation runs by itself until it is turned off or SpringBoard restarts.
//  Nothing is drawn while an app covers the home screen.
//

#ifndef snow_h
#define snow_h

#import <stdbool.h>

// amount: 10-300 %, 100 is the default. Both need an open SpringBoard session.
bool snow_apply_in_session(int amount);
bool snow_stop_in_session(void);
void snow_forget_remote_state(void);

#endif /* snow_h */
