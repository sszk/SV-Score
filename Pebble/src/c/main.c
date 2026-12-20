#include <pebble.h>
#include <math.h>
#include <stdlib.h>

#define K_TYPE MESSAGE_KEY_TYPE
#define K_REQUEST_ID MESSAGE_KEY_REQUEST_ID
#define K_MATCH_ID MESSAGE_KEY_MATCH_ID
#define K_HOME MESSAGE_KEY_HOME
#define K_AWAY MESSAGE_KEY_AWAY
#define K_STATUS MESSAGE_KEY_STATUS
#define K_SETS_HOME MESSAGE_KEY_SETS_HOME
#define K_SETS_AWAY MESSAGE_KEY_SETS_AWAY
#define K_P1H MESSAGE_KEY_P1H
#define K_P1A MESSAGE_KEY_P1A
#define K_P2H MESSAGE_KEY_P2H
#define K_P2A MESSAGE_KEY_P2A
#define K_P3H MESSAGE_KEY_P3H
#define K_P3A MESSAGE_KEY_P3A
#define K_P4H MESSAGE_KEY_P4H
#define K_P4A MESSAGE_KEY_P4A
#define K_P5H MESSAGE_KEY_P5H
#define K_P5A MESSAGE_KEY_P5A
#define K_UPDATED MESSAGE_KEY_UPDATED
#define K_ERROR MESSAGE_KEY_ERROR
#define K_LIST MESSAGE_KEY_LIST
#define K_LIST_END MESSAGE_KEY_LIST_END
#define K_SELECT MESSAGE_KEY_SELECT
#define K_INTERVAL MESSAGE_KEY_INTERVAL
#define K_VIBRATE MESSAGE_KEY_VIBRATE
#define K_ACTIVE_SET MESSAGE_KEY_ACTIVE_SET
#define K_START MESSAGE_KEY_START
#define K_HOME_ID MESSAGE_KEY_HOME_ID
#define K_AWAY_ID MESSAGE_KEY_AWAY_ID
enum { MSG_REFRESH = 1, MSG_SCORE = 2, MSG_ERROR = 3, MSG_LIST = 4, MSG_SELECT = 5, MSG_MOVE = 6 };
static Window *s_window;
static MenuLayer *s_menu;
static TextLayer *s_time, *s_status, *s_teams, *s_score, *s_sets, *s_rows, *s_updated;
#if defined(PBL_PLATFORM_GABBRO)
static BitmapLayer *s_home_logo_layer, *s_away_logo_layer;
static GBitmap *s_home_logo, *s_away_logo;
static Layer *s_score_digits;
static uint32_t s_home_rgb=0x555555,s_away_rgb=0x555555;
static char s_home_points_text[5]="--",s_away_points_text[5]="--";
#endif
static char s_status_text[24] = "Connecting...", s_teams_text[80] = "SV LEAGUE",
  s_score_text[18] = "-- : --", s_sets_text[12] = "-   -",
  s_rows_text[92] = "No score yet", s_updated_text[24] = "Waiting for phone",
  s_time_text[8] = "--:--";
static uint32_t s_request = 0;
static bool s_have_score = false;
static AppTimer *s_refresh_timer;
static bool s_list_mode = false;
static char s_match_ids[48][16], s_match_names[48][64];
static char s_saved_status[24], s_saved_rows[92];
static uint8_t s_match_count = 0, s_match_cursor = 0;
static bool s_receiving_list=false;
static bool s_round_layout = false;
static GRect s_score_rows_frame;
static char s_match_home_logos[48][16],s_match_away_logos[48][16];
static char s_current_home_logo[16],s_current_away_logo[16];
static void restore_score_view(void);
static void click_config(void *ctx);
static void back_click(ClickRecognizerRef r, void *ctx);
static uint8_t s_pending_type=0;
static uint32_t s_pending_request=0;
static int8_t s_pending_delta=0;
static char s_pending_match[16];
static void utf8_copy(char *dst,size_t size,const char *src){if(!size)return;if(!src)src="";size_t len=strlen(src);if(len<size){memcpy(dst,src,len+1);return;}size_t n=size-1,start=n;while(start&&((unsigned char)src[start]&0xc0)==0x80)start--;unsigned char lead=(unsigned char)src[start];size_t needed=(lead&0x80)==0?1:(lead&0xe0)==0xc0?2:(lead&0xf0)==0xe0?3:(lead&0xf8)==0xf0?4:1;if(start+needed>n)n=start;memcpy(dst,src,n);dst[n]=0;}

static void update_time(void) {
  time_t now = time(NULL);
  struct tm *local = localtime(&now);
  if (!local) return;
  if (clock_is_24h_style()) strftime(s_time_text, sizeof(s_time_text), "%H:%M", local);
  else strftime(s_time_text, sizeof(s_time_text), "%I:%M", local);
  if (!clock_is_24h_style() && s_time_text[0] == '0') memmove(s_time_text, s_time_text + 1, strlen(s_time_text));
  if (s_time) text_layer_set_text(s_time, s_time_text);
}
static void time_tick(struct tm *tick_time, TimeUnits units_changed) { update_time(); }

static void text_layer(TextLayer **layer, GRect frame, const char *font, GTextAlignment align) {
  *layer = text_layer_create(frame); text_layer_set_background_color(*layer, GColorClear);
  text_layer_set_text_color(*layer, GColorBlack); text_layer_set_font(*layer, fonts_get_system_font(font));
  text_layer_set_text_alignment(*layer, align); layer_add_child(window_get_root_layer(s_window), text_layer_get_layer(*layer));
}
#if defined(PBL_PLATFORM_GABBRO)
static uint32_t team_rgb(const char *team) {
  if(!team)return 0x555555;
#define TEAM_COLOR(id,rgb) if(strcmp(team,#id)==0)return rgb
  TEAM_COLOR(AAICHI,0x5500AA);TEAM_COLOR(AGEO,0x0055AA);TEAM_COLOR(ARANMARE,0x000055);
  TEAM_COLOR(ASTEMO,0xAA0000);TEAM_COLOR(DENSO,0xAA0055);TEAM_COLOR(FKAGOSHIMA,0x0000AA);
  TEAM_COLOR(GUNMA,0x00AAAA);TEAM_COLOR(HIMEJI,0xAA0055);TEAM_COLOR(HIROSHIMA,0xAA0000);
  TEAM_COLOR(HOKKAIDOYS,0x0055AA);TEAM_COLOR(MATSUMOTOTD,0xAA0000);TEAM_COLOR(NEC,0xAA0000);
  TEAM_COLOR(OKAYAMA,0x0055AA);TEAM_COLOR(OSAKA,0xAA0000);TEAM_COLOR(OSAKAB,0x0000AA);
  TEAM_COLOR(PFU,0x0055AA);TEAM_COLOR(SAGAHM,0x555500);TEAM_COLOR(SAKAI,0xAA5500);
  TEAM_COLOR(STINGSAICHI,0xAA0000);TEAM_COLOR(SUNTORY,0xAA0000);TEAM_COLOR(TOKYOGB,0x000055);
  TEAM_COLOR(TORAYSHIGA,0xAA5500);TEAM_COLOR(TRSHIZUOKA,0xAA5500);TEAM_COLOR(TOYAMA,0x0055AA);
  TEAM_COLOR(VOREAS,0x555555);TEAM_COLOR(WDNAGOYA,0xAAAA00);
#undef TEAM_COLOR
  return 0x555555;
}
static uint8_t score_segments(char ch){switch(ch){case '0':return 0x3f;case '1':return 0x06;case '2':return 0x5b;case '3':return 0x4f;case '4':return 0x66;case '5':return 0x6d;case '6':return 0x7d;case '7':return 0x07;case '8':return 0x7f;case '9':return 0x6f;case '-':return 0x40;default:return 0;}}
static void score_digit(GContext *ctx,char ch,int x,int y,int w,int h,GColor color){int t=5,half=h/2;GRect seg[7]={GRect(x+t,y,w-2*t,t),GRect(x+w-t,y+t,t,half-t),GRect(x+w-t,y+half,t,half-t),GRect(x+t,y+h-t,w-2*t,t),GRect(x,y+half,t,half-t),GRect(x,y+t,t,half-t),GRect(x+t,y+half-t/2,w-2*t,t)};uint8_t mask=score_segments(ch);graphics_context_set_fill_color(ctx,color);for(int i=0;i<7;i++)if(mask&(1<<i))graphics_fill_rect(ctx,seg[i],0,GCornerNone);}
static void score_digits(GContext *ctx,const char *value,GRect box,uint32_t rgb){size_t count=strlen(value);if(count>3)count=3;int w=count==3?14:20,gap=4,total=(int)count*w+((int)count-1)*gap,x=box.origin.x+(box.size.w-total)/2,y=box.origin.y+(box.size.h-46)/2;GColor color=GColorFromHEX(rgb);for(size_t i=0;i<count;i++)score_digit(ctx,value[i],x+(int)i*(w+gap),y,w,46,color);}
static void score_digits_update(Layer *layer,GContext *ctx){GRect bounds=layer_get_bounds(layer);int cx=bounds.size.w/2;GRect home=GRect(cx-54,1,52,bounds.size.h-2),away=GRect(cx+2,1,52,bounds.size.h-2);score_digits(ctx,s_home_points_text,home,s_home_rgb);score_digits(ctx,s_away_points_text,away,s_away_rgb);graphics_context_set_fill_color(ctx,GColorBlack);graphics_fill_rect(ctx,GRect(cx-2,bounds.size.h/2-8,4,4),0,GCornerNone);graphics_fill_rect(ctx,GRect(cx-2,bounds.size.h/2+4,4,4),0,GCornerNone);}
#endif
static void draw(void) {
  text_layer_set_text(s_status, s_status_text); text_layer_set_text(s_teams, s_teams_text);
  text_layer_set_text(s_score, s_score_text); text_layer_set_text(s_sets, s_sets_text);
  text_layer_set_text(s_rows, s_rows_text); text_layer_set_text(s_updated, s_updated_text);
#if defined(PBL_PLATFORM_GABBRO)
  if(s_score_digits)layer_mark_dirty(s_score_digits);
#endif
}
#if defined(PBL_PLATFORM_GABBRO)
static uint32_t logo_resource(const char *team) {
  if (!team) return 0;
#define LOGO(id) if (strcmp(team, #id) == 0) return RESOURCE_ID_LOGO_##id
  LOGO(AAICHI); LOGO(AGEO); LOGO(ARANMARE); LOGO(ASTEMO); LOGO(DENSO);
  LOGO(FKAGOSHIMA); LOGO(GUNMA); LOGO(HIMEJI); LOGO(HIROSHIMA);
  LOGO(HOKKAIDOYS); LOGO(MATSUMOTOTD); LOGO(NEC); LOGO(OKAYAMA);
  LOGO(OSAKA); LOGO(OSAKAB); LOGO(PFU); LOGO(SAGAHM); LOGO(SAKAI);
  LOGO(STINGSAICHI); LOGO(SUNTORY); LOGO(TOKYOGB); LOGO(TORAYSHIGA);
  LOGO(TRSHIZUOKA); LOGO(TOYAMA); LOGO(VOREAS); LOGO(WDNAGOYA);
#undef LOGO
  if (strcmp(team, "AICHI") == 0) return RESOURCE_ID_LOGO_AAICHI;
  return 0;
}
static void set_logo(BitmapLayer *layer, GBitmap **current, const char *team) {
  uint32_t resource = logo_resource(team);
  if (*current) { bitmap_layer_set_bitmap(layer, NULL); gbitmap_destroy(*current); *current = NULL; }
  if (resource) { *current = gbitmap_create_with_resource(resource); bitmap_layer_set_bitmap(layer, *current); }
}
#endif
static void send_request(bool manual) {
  DictionaryIterator *iter;
  if (app_message_outbox_begin(&iter) != APP_MSG_OK) return;
  dict_write_uint8(iter, K_TYPE, MSG_REFRESH); dict_write_uint32(iter, K_REQUEST_ID, ++s_request);
  dict_write_uint8(iter, K_SELECT, manual ? 1 : 0); dict_write_end(iter);
  app_message_outbox_send(); strcpy(s_status_text, "Updating..."); draw();
}
static void dispatch_action(uint8_t type,uint32_t request,const char *match,int8_t delta){DictionaryIterator *iter;if(app_message_outbox_begin(&iter)!=APP_MSG_OK){s_pending_type=type;s_pending_request=request;s_pending_delta=delta;utf8_copy(s_pending_match,sizeof(s_pending_match),match);return;}dict_write_uint8(iter,K_TYPE,type);dict_write_uint32(iter,K_REQUEST_ID,request);if(type==MSG_SELECT)dict_write_cstring(iter,K_SELECT,match?match:"");else if(type==MSG_MOVE)dict_write_int8(iter,K_SELECT,delta);dict_write_end(iter);AppMessageResult result=app_message_outbox_send();if(result!=APP_MSG_OK){s_pending_type=type;s_pending_request=request;s_pending_delta=delta;utf8_copy(s_pending_match,sizeof(s_pending_match),match);}}
static void outbox_sent(DictionaryIterator *iter,void *ctx){if(!s_pending_type)return;uint8_t type=s_pending_type;uint32_t request=s_pending_request;int8_t delta=s_pending_delta;char match[sizeof(s_pending_match)];strcpy(match,s_pending_match);s_pending_type=0;dispatch_action(type,request,match,delta);}
static uint16_t menu_get_count(MenuLayer *menu, uint16_t section, void *ctx) { return s_match_count; }
static int16_t menu_get_height(MenuLayer *menu, MenuIndex *cell, void *ctx) { return 44; }
static void menu_draw_row(GContext *ctx, const Layer *cell_layer, MenuIndex *cell, void *ctx_data) {
  if(cell->row < s_match_count) menu_cell_basic_draw(ctx, cell_layer, s_match_names[cell->row], NULL, NULL);
}
static void menu_select(MenuLayer *menu, MenuIndex *cell, void *ctx) {
  if(cell->row >= s_match_count)return;
  dispatch_action(MSG_SELECT,++s_request,s_match_ids[cell->row],0);
  s_list_mode=false;restore_score_view();strcpy(s_status_text,"Loading score...");draw();
}
static void redraw_list(void) {
  layer_set_hidden(text_layer_get_layer(s_teams),true);layer_set_hidden(text_layer_get_layer(s_score),true);
  layer_set_hidden(text_layer_get_layer(s_sets),true);layer_set_hidden(text_layer_get_layer(s_updated),true);
  layer_set_hidden(text_layer_get_layer(s_rows),true);
#if defined(PBL_PLATFORM_GABBRO)
  if(s_home_logo_layer)layer_set_hidden(bitmap_layer_get_layer(s_home_logo_layer),true);
  if(s_away_logo_layer)layer_set_hidden(bitmap_layer_get_layer(s_away_logo_layer),true);
  if(s_score_digits)layer_set_hidden(s_score_digits,true);
#endif
  if(s_menu){layer_set_hidden(menu_layer_get_layer(s_menu),false);menu_layer_reload_data(s_menu);menu_layer_set_click_config_onto_window(s_menu,s_window);window_single_click_subscribe(BUTTON_ID_BACK,back_click);}
  strcpy(s_status_text,"Today matches");draw();
}
static void restore_score_view(void) {
  window_set_click_config_provider(s_window,click_config);
  layer_set_hidden(text_layer_get_layer(s_teams),false);layer_set_hidden(text_layer_get_layer(s_score),false);
  layer_set_hidden(text_layer_get_layer(s_sets),false);layer_set_hidden(text_layer_get_layer(s_updated),false);
#if defined(PBL_PLATFORM_GABBRO)
  if(s_home_logo_layer){layer_set_frame(bitmap_layer_get_layer(s_home_logo_layer),GRect(4,94,72,72));layer_set_hidden(bitmap_layer_get_layer(s_home_logo_layer),false);set_logo(s_home_logo_layer,&s_home_logo,s_current_home_logo);}
  if(s_away_logo_layer){layer_set_frame(bitmap_layer_get_layer(s_away_logo_layer),GRect(184,94,72,72));layer_set_hidden(bitmap_layer_get_layer(s_away_logo_layer),false);set_logo(s_away_logo_layer,&s_away_logo,s_current_away_logo);}
#endif
  if(s_menu)layer_set_hidden(menu_layer_get_layer(s_menu),true);
  layer_set_hidden(text_layer_get_layer(s_rows),false);
  text_layer_set_font(s_rows,fonts_get_system_font(FONT_KEY_GOTHIC_28_BOLD));layer_set_frame(text_layer_get_layer(s_rows),s_score_rows_frame);
  strcpy(s_status_text,s_saved_status);strcpy(s_rows_text,s_saved_rows);draw();
}
static void move_cursor(int delta) { if(!s_match_count)return; s_match_cursor=(s_match_cursor+s_match_count+delta)%s_match_count; menu_layer_set_selected_index(s_menu,(MenuIndex){.row=s_match_cursor,.section=0},MenuRowAlignCenter,false); }
static void back_click(ClickRecognizerRef r, void *ctx) { if(s_list_mode){++s_request;s_list_mode=false;restore_score_view();}else window_stack_pop(true); }
static void move_match(int delta) { dispatch_action(MSG_MOVE,++s_request,NULL,(int8_t)delta);strcpy(s_status_text,"Selecting match...");draw(); }
static void up(ClickRecognizerRef r, void *ctx) { if(s_list_mode)move_cursor(-1);else move_match(-1); }
static void down(ClickRecognizerRef r, void *ctx) { if(s_list_mode)move_cursor(1);else move_match(1); }
static void select_click(ClickRecognizerRef r, void *ctx) {
  if(s_list_mode && s_match_count) { dispatch_action(MSG_SELECT,++s_request,s_match_ids[s_match_cursor],0);s_list_mode=false;restore_score_view(); }
  else if(s_list_mode) { dispatch_action(MSG_REFRESH,++s_request,NULL,0);s_list_mode=false;restore_score_view(); }
  else { snprintf(s_saved_status,sizeof(s_saved_status),"%s",s_status_text);snprintf(s_saved_rows,sizeof(s_saved_rows),"%s",s_rows_text);s_list_mode=true;dispatch_action(MSG_LIST,++s_request,NULL,0); }
  if(s_list_mode){s_match_count=0;s_receiving_list=false;redraw_list();strcpy(s_status_text,"Loading matches...");draw();}else{strcpy(s_status_text,"Loading score...");draw();}
}
static void select_long(ClickRecognizerRef r, void *ctx) { send_request(true); }
static void click_config(void *ctx) {
  if(s_list_mode&&s_menu){menu_layer_set_click_config_onto_window(s_menu,s_window);window_single_click_subscribe(BUTTON_ID_BACK,back_click);return;}
  window_single_click_subscribe(BUTTON_ID_UP, up); window_single_click_subscribe(BUTTON_ID_DOWN, down);
  window_single_click_subscribe(BUTTON_ID_SELECT, select_click);
  window_single_click_subscribe(BUTTON_ID_BACK, back_click);
  window_long_click_subscribe(BUTTON_ID_SELECT, 700, select_long, NULL);
}
static void receive(DictionaryIterator *iter, void *ctx) {
  Tuple *t = dict_find(iter, K_TYPE), *req = dict_find(iter, K_REQUEST_ID);
  if (!t) return;
  if (req && req->value->uint32 != s_request) return;
  if (t->value->uint8 == MSG_LIST) {
    Tuple *list=dict_find(iter,K_LIST); if(!list)return;
    if(!s_receiving_list){s_match_count=0;s_receiving_list=true;}char copy[512];utf8_copy(copy,sizeof(copy),list->value->cstring);char *p=copy;while(*p&&s_match_count<48){char *entry=p;char *end=strchr(p,';');if(end)*end=0;char *sep=strchr(entry,'~');if(!sep)break;*sep++=0;char *name=strchr(sep,'~');if(name)*name++=0;char *home_logo=name?strchr(name,'~'):NULL;if(home_logo)*home_logo++=0;char *away_logo=home_logo?strchr(home_logo,'~'):NULL;if(away_logo)*away_logo++=0;
      utf8_copy(s_match_ids[s_match_count],sizeof(s_match_ids[0]),entry);snprintf(s_match_names[s_match_count],sizeof(s_match_names[0]),"%s・%s",sep,name?name:"");utf8_copy(s_match_home_logos[s_match_count],sizeof(s_match_home_logos[0]),home_logo);utf8_copy(s_match_away_logos[s_match_count],sizeof(s_match_away_logos[0]),away_logo);s_match_count++;if(!end)break;p=end+1;}
    s_list_mode=true;Tuple *list_end=dict_find(iter,K_LIST_END);if(list_end&&list_end->value->uint8){s_receiving_list=false;s_match_cursor=0;if(s_menu)menu_layer_set_selected_index(s_menu,(MenuIndex){.row=0,.section=0},MenuRowAlignNone,false);redraw_list();}return;
  }
  if (t->value->uint8 == MSG_ERROR) {
    if(s_list_mode){s_list_mode=false;s_receiving_list=false;restore_score_view();}
    Tuple *e = dict_find(iter, K_ERROR); snprintf(s_status_text, sizeof(s_status_text), "%s", e ? e->value->cstring : "Update failed");
    if (!s_have_score) strcpy(s_updated_text, "No saved score");
    draw(); return;
  }
  if (t->value->uint8 != MSG_SCORE) return;
  // A delayed score response can share a request ID with the list request.
  // Never let it hide the list while the list response is pending or visible.
  if(s_list_mode)return;
  s_list_mode=false;
  Tuple *home=dict_find(iter,K_HOME), *away=dict_find(iter,K_AWAY), *status=dict_find(iter,K_STATUS);
  Tuple *sh=dict_find(iter,K_SETS_HOME), *sa=dict_find(iter,K_SETS_AWAY), *active=dict_find(iter,K_ACTIVE_SET);
  Tuple *upd=dict_find(iter,K_UPDATED), *start=dict_find(iter,K_START);
  if (home) snprintf(s_teams_text,sizeof(s_teams_text),"%s  %s",home->value->cstring,away?away->value->cstring:"?");
#if defined(PBL_PLATFORM_GABBRO)
  Tuple *home_id=dict_find(iter,K_HOME_ID), *away_id=dict_find(iter,K_AWAY_ID);
  snprintf(s_current_home_logo,sizeof(s_current_home_logo),"%.15s",home_id?home_id->value->cstring:"");
  snprintf(s_current_away_logo,sizeof(s_current_away_logo),"%.15s",away_id?away_id->value->cstring:"");
  set_logo(s_home_logo_layer,&s_home_logo,s_current_home_logo);
  set_logo(s_away_logo_layer,&s_away_logo,s_current_away_logo);
#endif
  snprintf(s_status_text,sizeof(s_status_text),"%s%s",status?status->value->cstring:"Unknown",active&&active->value->uint8?"  SET":"");
  snprintf(s_sets_text,sizeof(s_sets_text),"%u   %u",sh?sh->value->uint8:0,sa?sa->value->uint8:0);
  Tuple *h[5]={dict_find(iter,K_P1H),dict_find(iter,K_P2H),dict_find(iter,K_P3H),dict_find(iter,K_P4H),dict_find(iter,K_P5H)};
  Tuple *a[5]={dict_find(iter,K_P1A),dict_find(iter,K_P2A),dict_find(iter,K_P3A),dict_find(iter,K_P4A),dict_find(iter,K_P5A)};
  int current = active ? active->value->uint8 : 0; int best = current > 0 && current <= 5 ? current-1 : 0;
  if (!current) for (int i=4;i>=0;i--) if (h[i] && a[i] && h[i]->value->int32 >= 0 && a[i]->value->int32 >= 0) {best=i;break;}
  bool scheduled = status && strcmp(status->value->cstring,"Scheduled")==0;
#if defined(PBL_PLATFORM_GABBRO)
  s_home_rgb=team_rgb(s_current_home_logo);s_away_rgb=team_rgb(s_current_away_logo);
#endif
  if (!scheduled && h[best] && a[best] && h[best]->value->int32 >= 0 && h[best]->value->int32 <= 999 && a[best]->value->int32 >= 0 && a[best]->value->int32 <= 999) {
    uint16_t home_points=(uint16_t)h[best]->value->int32, away_points=(uint16_t)a[best]->value->int32;
    snprintf(s_score_text,sizeof(s_score_text),"%u : %u",(unsigned)home_points,(unsigned)away_points);
#if defined(PBL_PLATFORM_GABBRO)
    snprintf(s_home_points_text,sizeof(s_home_points_text),"%u",(unsigned)home_points);
    snprintf(s_away_points_text,sizeof(s_away_points_text),"%u",(unsigned)away_points);
#endif
  } else {strcpy(s_score_text,"-- : --");
#if defined(PBL_PLATFORM_GABBRO)
    strcpy(s_home_points_text,"--");strcpy(s_away_points_text,"--");
#endif
  }
  char rows[92]="",home_row[40]="H",away_row[40]="A";size_t home_used=1,away_used=1;
  bool has_points=false;
  for(int i=0;i<5;i++) {
    char hs[8],as[8];bool valid=h[i]&&a[i]&&h[i]->value->int32>=0&&a[i]->value->int32>=0;
    if(valid){snprintf(hs,sizeof(hs),"%d",(int)h[i]->value->int32);snprintf(as,sizeof(as),"%d",(int)a[i]->value->int32);has_points=true;}
    else {strcpy(hs,"-");strcpy(as,"-");}
    int hn=snprintf(home_row+home_used,sizeof(home_row)-home_used,"%s%s",i?"  ":" ",hs);
    int an=snprintf(away_row+away_used,sizeof(away_row)-away_used,"%s%s",i?"  ":" ",as);
    if(hn>0)home_used+=(size_t)hn;
    if(an>0)away_used+=(size_t)an;
  }
  if(has_points)snprintf(rows,sizeof(rows),"%s\n%s",home_row,away_row);
  else snprintf(rows,sizeof(rows),"%s",scheduled&&start?start->value->cstring:"No set scores");
  snprintf(s_rows_text,sizeof(s_rows_text),"%s",rows);
  snprintf(s_updated_text,sizeof(s_updated_text),"Updated %s",upd?upd->value->cstring:"--:--"); s_have_score=true; draw();
}
static void failed(DictionaryIterator *iter, AppMessageResult reason, void *ctx) { if(s_pending_type)outbox_sent(iter,ctx);if(!s_have_score) strcpy(s_status_text,"Phone unavailable"); draw(); }
static void inbox_dropped(AppMessageResult reason, void *ctx) { if(!s_have_score) strcpy(s_status_text,"Message dropped"); draw(); }
static void tick(void *ctx) { if(!s_list_mode)send_request(false);s_refresh_timer=app_timer_register(30000,tick,NULL); }
static void load(Window *window) {
  Layer *root=window_get_root_layer(window); GRect b=layer_get_bounds(root); bool round=b.size.w>220;
  int top=round?33:30;
  #define LINE(y,h) ({ int d1=abs((y)-130),d2=abs((y)+(h)-130),d=d1>d2?d1:d2; int w=(int)(2.0*sqrt(130.0*130.0-d*d))-16; if(w<80)w=80; GRect((b.size.w-w)/2,(y),w,(h)); })
  GRect time_frame,status_frame,teams_frame,score_frame,sets_frame,rows_frame,updated_frame;
  s_round_layout=round;
  if(round){time_frame=LINE(0,30);status_frame=LINE(top,21);teams_frame=GRect(56,top+21,148,22);score_frame=LINE(top+42,49);sets_frame=LINE(top+91,32);rows_frame=LINE(top+123,72);updated_frame=LINE(top+198,20);
#if defined(PBL_PLATFORM_GABBRO)
    s_home_logo_layer=bitmap_layer_create(GRect(4,94,72,72));s_away_logo_layer=bitmap_layer_create(GRect(184,94,72,72));
    bitmap_layer_set_compositing_mode(s_home_logo_layer,GCompOpSet);bitmap_layer_set_compositing_mode(s_away_logo_layer,GCompOpSet);
    layer_add_child(root,bitmap_layer_get_layer(s_home_logo_layer));layer_add_child(root,bitmap_layer_get_layer(s_away_logo_layer));
#endif
  }
  else {int w=b.size.w-12,l=6;time_frame=GRect(l,0,w,30);status_frame=GRect(l,top,w,21);teams_frame=GRect(l,top+21,w,22);score_frame=GRect(l,top+42,w,49);sets_frame=GRect(l,top+91,w,22);rows_frame=GRect(l,top+112,w,60);updated_frame=GRect(l,top+180,w,20);}
  text_layer(&s_time,time_frame,FONT_KEY_GOTHIC_24,GTextAlignmentCenter);
  text_layer(&s_status,status_frame,FONT_KEY_GOTHIC_18_BOLD,GTextAlignmentCenter);
  text_layer(&s_teams,teams_frame,FONT_KEY_GOTHIC_18_BOLD,GTextAlignmentCenter);
  text_layer(&s_score,score_frame,FONT_KEY_BITHAM_42_BOLD,GTextAlignmentCenter);
#if defined(PBL_PLATFORM_GABBRO)
  if(round){text_layer_set_text_color(s_score,GColorClear);text_layer_set_background_color(s_score,GColorClear);s_score_digits=layer_create(score_frame);layer_set_update_proc(s_score_digits,score_digits_update);layer_add_child(root,s_score_digits);}
#endif
  text_layer(&s_sets,sets_frame,round?FONT_KEY_GOTHIC_28_BOLD:FONT_KEY_GOTHIC_18,GTextAlignmentCenter);
  text_layer(&s_rows,rows_frame,FONT_KEY_GOTHIC_14,GTextAlignmentCenter);
  s_score_rows_frame=rows_frame;text_layer_set_font(s_rows,fonts_get_system_font(FONT_KEY_GOTHIC_28_BOLD));
  s_menu=menu_layer_create(GRect(0,status_frame.origin.y+status_frame.size.h,b.size.w,b.size.h-status_frame.origin.y-status_frame.size.h));
  menu_layer_set_callbacks(s_menu,NULL,(MenuLayerCallbacks){.get_num_rows=menu_get_count,.get_cell_height=menu_get_height,.draw_row=menu_draw_row,.select_click=menu_select});
  menu_layer_set_click_config_onto_window(s_menu,window);layer_add_child(root,menu_layer_get_layer(s_menu));layer_set_hidden(menu_layer_get_layer(s_menu),true);
  text_layer(&s_updated,updated_frame,FONT_KEY_GOTHIC_14,GTextAlignmentCenter);
  update_time();
  window_set_click_config_provider(s_window,click_config);
  #undef LINE
  draw();
}
static void unload(Window *window) {
  text_layer_destroy(s_time);
#if defined(PBL_PLATFORM_GABBRO)
  if(s_score_digits)layer_destroy(s_score_digits);
  if(s_home_logo)gbitmap_destroy(s_home_logo);
  if(s_away_logo)gbitmap_destroy(s_away_logo);
  if(s_home_logo_layer)bitmap_layer_destroy(s_home_logo_layer);
  if(s_away_logo_layer)bitmap_layer_destroy(s_away_logo_layer);
#endif
  if(s_menu)menu_layer_destroy(s_menu);
  text_layer_destroy(s_status); text_layer_destroy(s_teams); text_layer_destroy(s_score);
  text_layer_destroy(s_sets); text_layer_destroy(s_rows); text_layer_destroy(s_updated);
}
static void init(void) {
  tick_timer_service_subscribe(MINUTE_UNIT, time_tick);
  s_window=window_create(); window_set_window_handlers(s_window,(WindowHandlers){.load=load,.unload=unload});
  window_stack_push(s_window,true);
  app_message_register_inbox_received(receive); app_message_register_inbox_dropped(inbox_dropped);
  app_message_register_outbox_sent(outbox_sent);
  app_message_register_outbox_failed(failed); app_message_open(1024,1024);
  s_refresh_timer=app_timer_register(30000,tick,NULL); send_request(false);
}
static void deinit(void) { tick_timer_service_unsubscribe(); if(s_refresh_timer)app_timer_cancel(s_refresh_timer); window_destroy(s_window); }
int main(void) { init(); app_event_loop(); deinit(); }
