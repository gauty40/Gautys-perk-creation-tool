// @augment major Kindred Spirit | The wisp never leaves, but its copies deal 50% damage.
// @augment major Split Shot | The wisp shoots the nearest other zombie instead of copying your target.
// @augment major Spirit Bomb | When the wisp's time runs out it bursts, hurting zombies within 300 units of you.
// @augment minor Quick Summon | 30% fewer kills to summon the wisp.
// @augment minor Lingering Spirit | The wisp stays 50% longer.
// @augment minor Soul Feast | Each kill the wisp makes adds 1 second to its time.
// @augment minor Recycled Rounds | Each kill the wisp makes puts a bullet back in your magazine.


#using scripts\common\ai\aitypes\shared\zombie\zombie_utils;
#using scripts\common\callbacks;
#using scripts\common\trace;
#using scripts\common\utility;
#using scripts\mp\common\perks\zombie\zombie_perks;
#using scripts\mp\damagefeedback;
#using scripts\mp\mp_agent_damage;
#using scripts\mp\common\utility\weapon;
#namespace perk_twin_spirit;


function twin_spirit_always_on()
{
    return 0;
}

function twin_spirit_echo_delay()
{
    return 0;
}
autoexec twin_spirit_init()
{
    level thread twin_spirit_register_perk();
}
function twin_spirit_register_perk()
{
    level endon( #"game_ended" );
    level utility::flag_wait_all( "StartGameTypeCallbackFinished", "zombie_perks_init_complete" );
    if ( !level.zombie_perks_in_use )
    {
        return;
    }
    if ( !isdefined( level.cp_register ) || !isdefined( level.cp_register_native ) )
    {
        twin_spirit_status( "custom perk manager unavailable" );
        return;
    }
    def = [];
    def["id"] = "twin_spirit";
    def["creator"] = "Gauty";
    def["code"] = 98;
    def["name"] = "Twin Shot";
    def["icon_material"] = "ui_icon_perks_twin_shot";
    def["description"] = "Kills summon a wisp for a while, like Wisp Tea, and it slowly charges on its own too. Every shot you fire, the wisp fires a copy at the same target.";
    def["price"] = 2500;
    def["drink_from"] = "specialty_juggernog";
    def["on_give"] = &give_twin_spirit_perk;
    def["on_take"] = &take_twin_spirit_perk;
    if ( !level [[ level.cp_register ]]( def ) )
    {
        twin_spirit_status( "registration rejected" );
        return;
    }
    level [[ level.cp_register_native ]]( "twin_spirit", level.cp_defs["twin_spirit"] );
    level callback::add( #"on_ai_killed", &twin_spirit_on_kill );
    twin_spirit_status( "registered" );
}
function give_twin_spirit_perk()
{
    self notify( #"twin_spirit_taken" );
    self.ts_kills = 0;

    if ( !isdefined( self.a_func_zombie_agent_damage_callback ) || !arraycontains( self.a_func_zombie_agent_damage_callback, &twin_spirit_on_zombie_damage ) )
    {
        self zombie_utils::register_zombie_agent_damage_callback( &twin_spirit_on_zombie_damage );
    }
    twin_spirit_status( "given, damage hooks on player: " + self.a_func_zombie_agent_damage_callback.size );
    self thread twin_spirit_fire_watch();

    self thread twin_spirit_keep_alive();
    self thread twin_spirit_meter();
}


function twin_spirit_meter()
{
    self endon( #"disconnect" );
    self endon( #"twin_spirit_taken" );
    while ( true )
    {

        if ( !isdefined( self.ts_mover ) && !self twin_spirit_kindred() && isalive( self ) && self.sessionstate == "playing" )
        {
            self twin_spirit_add_charge( self twin_spirit_need() * 0.2 / twin_spirit_passive_seconds() );
        }
        if ( isdefined( self.ts_mover ) )
        {
            if ( self twin_spirit_kindred() || !isdefined( self.ts_expire_at ) ) self.ts_pct = 100;
            else self.ts_pct = int( clamp( ( self.ts_expire_at - gettime() ) * 100 / max( 1, self.ts_total_ms ?? 30000 ), 0, 100 ) );
        }
        else self.ts_pct = int( clamp( ( self.ts_kills ?? 0 ) * 100 / self twin_spirit_need(), 0, 100 ) );
        wait 0.2;
    }
}

function twin_spirit_need()
{
    self.ts_need_v = level.perkbundles[ "specialty_w_mod" ].var_76b6fd591d237684 ?? 10;
    if ( self twin_spirit_has_minor( 1 ) ) self.ts_need_v = int( max( 1, self.ts_need_v * 0.7 + 0.5 ) );
    return self.ts_need_v;
}
function take_twin_spirit_perk( b_pause, str_perk, str_result, n_slot )
{
    self notify( #"twin_spirit_taken" );
    self.ts_pct = 0;

    self twin_spirit_delete();
}


function twin_spirit_has_major( n )
{
    return ( self.cp_twin_spirit_major ?? 0 ) == n;
}
function twin_spirit_has_minor( n )
{
    return ( self.cp_twin_spirit_minor ?? 0 ) == n || ( self.cp_twin_spirit_bonus ?? 0 ) == n;
}

function twin_spirit_kindred()
{
    return twin_spirit_always_on() || self twin_spirit_has_major( 1 );
}

function twin_spirit_keep_alive()
{
    self endon( #"disconnect" );
    self endon( #"twin_spirit_taken" );
    while ( true )
    {
        if ( self twin_spirit_kindred() )
        {

            if ( !isdefined( self.ts_mover ) && isalive( self ) && self.sessionstate == "playing" )
            {
                self twin_spirit_spawn();
                self.ts_expire_at = undefined;
            }
        }
        else if ( isdefined( self.ts_mover ) && ( self.ts_expire_at ?? 0 ) + 2000 < gettime() )
        {
            self twin_spirit_delete();
        }
        wait 1;
    }
}

function twin_spirit_on_kill( params )
{
    if ( !isdefined( params ) || !isplayer( params.eattacker ) )
    {
        return;
    }
    level.ts_player = params.eattacker;
    if ( !level.ts_player zombie_perks::has_perk( "specialty_twin_spirit" ) )
    {
        return;
    }

    if ( isdefined( level.ts_player.ts_mover ) && isdefined( self.ts_wisp_hit ) && gettime() - self.ts_wisp_hit < 300 )
    {
        level.ts_player twin_spirit_wisp_kill();
    }
    if ( level.ts_player twin_spirit_kindred() || isdefined( level.ts_player.ts_mover ) )
    {
        return;
    }
    level.ts_player twin_spirit_add_charge( 1 );
}

function twin_spirit_add_charge( n_kills )
{
    self.ts_kills = ( self.ts_kills ?? 0 ) + n_kills;
    if ( self.ts_kills < self twin_spirit_need() ) return;
    self.ts_kills = 0;
    self.ts_time = level.perkbundles[ "specialty_w_mod" ].wmodsummontime ?? 30;
    if ( self twin_spirit_has_minor( 2 ) ) self.ts_time = self.ts_time * 1.5;
    self twin_spirit_spawn();
    self.ts_total_ms = int( self.ts_time * 1000 );
    self.ts_expire_at = gettime() + self.ts_total_ms;
    self thread twin_spirit_expire( self.ts_wisp_id );
}

function twin_spirit_passive_seconds()
{
    return 150;
}

function twin_spirit_wisp_kill()
{
    if ( self twin_spirit_has_minor( 3 ) && isdefined( self.ts_expire_at ) ) self.ts_expire_at = self.ts_expire_at + 1000;
    if ( self twin_spirit_has_minor( 4 ) )
    {
        self.ts_rr_gun = self getcurrentweapon();
        if ( isdefined( self.ts_rr_gun ) && !isnullweapon( self.ts_rr_gun ) && !weapon::iscacmeleeweapon( self.ts_rr_gun ) )
        {
            self.ts_rr_clip = self getweaponammoclip( self.ts_rr_gun );
            if ( self.ts_rr_clip < weaponclipsize( self.ts_rr_gun ) ) self setweaponammoclip( self.ts_rr_gun, self.ts_rr_clip + 1 );
        }
    }
}


function twin_spirit_expire( n_id )
{
    self endon( #"disconnect" );
    self endon( #"twin_spirit_taken" );
    while ( true )
    {
        wait 0.25;
        if ( !isdefined( self.ts_mover ) || ( self.ts_wisp_id ?? 0 ) != n_id || self twin_spirit_kindred() ) return;
        if ( gettime() >= ( self.ts_expire_at ?? 0 ) ) break;
    }
    if ( self twin_spirit_has_major( 3 ) ) self twin_spirit_bomb();
    self twin_spirit_delete();
}

function twin_spirit_bomb()
{
    self.ts_bomb_pos = self.origin;
    if ( isdefined( level._effect[ #"w_mod_despawn" ] ) ) playfx( level._effect[ #"w_mod_despawn" ], self.ts_bomb_pos + ( 0, 0, 40 ) );
    foreach ( zombie in getaiarray() )
    {
        if ( !isdefined( zombie ) || !isalive( zombie ) || !isagent( zombie ) || zombie.team === self.team ) continue;
        if ( distancesquared( zombie.origin, self.ts_bomb_pos ) > 90000 ) continue;
        self.ts_bomb_dmg = int( max( 1, ( zombie.maxhealth ?? zombie.health ) * ( ( zombie.aicategory ?? "normal" ) == "normal" ? 0.5 : 0.1 ) ) );
        if ( isdefined( level._effect[ #"w_mod_damage" ] ) ) playfx( level._effect[ #"w_mod_damage" ], zombie.origin + ( 0, 0, 40 ) );
        zombie.ts_echo = 1;
        zombie dodamage( self.ts_bomb_dmg, self.ts_bomb_pos, self, self, "MOD_UNKNOWN", "<explicitweaponnone>", "torso_upper", undefined, 1073807360 );
        if ( isdefined( zombie ) ) zombie.ts_echo = undefined;
    }
}

function twin_spirit_use_chicken()
{
    return 0;
}
function twin_spirit_spawn()
{
    if ( isdefined( self.ts_mover ) )
    {
        return;
    }

    self.ts_wisp_id = ( self.ts_wisp_id ?? 0 ) + 1;
    self.ts_spawn_pos = self twin_spirit_hover_pos();
    if ( twin_spirit_use_chicken() )
    {

        self.ts_mover = utility::spawn_model( "ztron_chicken", self.ts_spawn_pos, self.angles );
        self thread twin_spirit_orbit();
        return;
    }
    if ( !isdefined( level.perkbundles[ "specialty_w_mod" ] ) || !isdefined( level.perkbundles[ "specialty_w_mod" ].var_10289c72a22feea1 ) )
    {
        twin_spirit_status( "no Wisp Tea bundle on this map" );
        return;
    }

    self.ts_mover = utility::spawn_model( "tag_origin", self.ts_spawn_pos, self.angles );
    self.ts_wisp = spawnscriptable( level.perkbundles[ "specialty_w_mod" ].var_10289c72a22feea1, self.ts_spawn_pos, self.angles );
    self.ts_wisp utility::scriptable_setparententity( self.ts_mover );
    self.ts_wisp utility::scriptable_setpartstate( "wisp", "on" );
    self.ts_wisp utility::scriptable_setpartstate( "audio", "on_default" );
    if ( isdefined( level._effect[ #"w_mod_spawn" ] ) ) playfxontag( level._effect[ #"w_mod_spawn" ], self.ts_mover, "tag_origin" );
    self thread twin_spirit_orbit();
    twin_spirit_status( "wisp spawned" );
}


function twin_spirit_hover_pos()
{
    self.ts_yaw = ( 0, self getplayerangles()[ 1 ], 0 );
    return self geteye() + anglestoright( self.ts_yaw ) * 22 + ( 0, 0, 14 ) + anglestoforward( self.ts_yaw ) * -4;
}
function twin_spirit_orbit()
{

    self notify( #"twin_spirit_orbit" );
    self endon( #"twin_spirit_orbit" );
    self endon( #"disconnect" );
    self endon( #"twin_spirit_taken" );
    self endon( #"twin_spirit_gone" );
    while ( isdefined( self.ts_mover ) )
    {
        if ( !isalive( self ) || !( self.sessionstate == "playing" ) )
        {
            self thread twin_spirit_delete();
            return;
        }
        self.ts_orbit_pos = self twin_spirit_hover_pos();

        self.ts_mover rotateto( ( 0, self.angles[ 1 ], 0 ), 0.1 );

        if ( distancesquared( self.ts_mover.origin, self.ts_orbit_pos ) > 250000 )
        {
            self.ts_mover.origin = self.ts_orbit_pos;
        }
        else
        {
            self.ts_mover moveto( self.ts_orbit_pos, 0.05 );
        }
        wait 0.05;
    }
}
function twin_spirit_delete()
{
    self notify( #"twin_spirit_gone" );
    if ( isdefined( self.ts_wisp ) && isdefined( level._effect[ #"w_mod_despawn" ] ) && isdefined( self.ts_mover ) ) playfx( level._effect[ #"w_mod_despawn" ], self.ts_mover.origin );
    if ( isdefined( self.ts_wisp ) && self.ts_wisp isscriptableinstance() ) self.ts_wisp freescriptable();
    if ( isdefined( self.ts_mover ) ) self.ts_mover delete();
    self.ts_wisp = undefined;
    self.ts_mover = undefined;
}

function twin_spirit_on_zombie_damage( params )
{
    if ( !isdefined( params ) || isdefined( self.ts_echo ) || !isplayer( params.eattacker ) || !isdefined( params.eattacker.ts_mover ) )
    {
        return params.idamage;
    }

    if ( ( params.eattacker.ts_pending ?? 0 ) > 0 && gettime() - ( params.eattacker.ts_fire_time ?? 0 ) < 250 )
    {
        params.eattacker.ts_pending = params.eattacker.ts_pending - 1;

        self.ts_wisp_hit = gettime();
        if ( params.eattacker twin_spirit_has_major( 1 ) ) return int( max( 1, params.idamage * 0.5 ) );
        return params.idamage;
    }
    level.ts_seen = ( level.ts_seen ?? 0 ) + 1;
    if ( !isdefined( params.smeansofdeath ) || !( issubstr( params.smeansofdeath, "BULLET" ) || params.smeansofdeath == "MOD_HEAD_SHOT" ) )
    {
        return params.idamage;
    }

    params.eattacker thread twin_spirit_measure( self, params.idamage, self.health );
    return params.idamage;
}

function twin_spirit_measure( e_zombie, n_damage, n_health_before )
{
    self endon( #"disconnect" );
    self.ts_shot_damage = n_damage;
    waitframe();
    if ( isdefined( e_zombie ) && isalive( e_zombie ) && isdefined( n_health_before ) && n_health_before - e_zombie.health > n_damage )
    {
        self.ts_shot_damage = n_health_before - e_zombie.health;
    }
}

function twin_spirit_fire_watch()
{
    self endon( #"disconnect" );
    self endon( #"twin_spirit_taken" );
    while ( true )
    {
        self waittill( #"weapon_fired" );

        if ( ( self.ts_mb_expect ?? 0 ) > 0 && gettime() - ( self.ts_mb_time ?? 0 ) < 150 )
        {
            self.ts_mb_expect = self.ts_mb_expect - 1;
            continue;
        }
        level.ts_shots = ( level.ts_shots ?? 0 ) + 1;
        if ( !isdefined( self.ts_mover ) )
        {
            continue;
        }
        self.ts_fire_weapon = self getcurrentweapon();
        if ( !isdefined( self.ts_fire_weapon ) || weapon::iscacmeleeweapon( self.ts_fire_weapon ) )
        {
            continue;
        }
        self.ts_fire_eye = self geteye();
        self.ts_fire_dir = anglestoforward( self getplayerangles() );

        self thread twin_spirit_wisp_shot( self.ts_fire_weapon, self.ts_fire_eye, self.ts_fire_dir );
    }
}
function twin_spirit_wisp_shot( w_weapon, v_eye, v_dir )
{
    self endon( #"disconnect" );

    self.ts_aim_end = v_eye + v_dir * 8000;
    self.ts_aim_hit = physics_raycast( v_eye, self.ts_aim_end, trace::create_default_contents(), undefined, 0, "physicsquery_closest", 0, 0 );
    self.ts_shot_pos = self.ts_aim_end;
    self.ts_shot_ent = undefined;
    if ( isdefined( self.ts_aim_hit[ 0 ] ) )
    {
        self.ts_shot_pos = self.ts_aim_hit[ 0 ][ "position" ] ?? self.ts_aim_end;
        self.ts_shot_ent = self.ts_aim_hit[ 0 ][ "entity" ];
    }

    self twin_spirit_wisp_wait( w_weapon, self.ts_shot_pos, self.ts_shot_ent, self.ts_shot_damage ?? 0 );
}
function twin_spirit_wisp_wait( w_weapon, v_pos, e_target, n_damage )
{
    if ( twin_spirit_echo_delay() > 0 ) wait twin_spirit_echo_delay();
    if ( !isdefined( self.ts_mover ) )
    {
        return;
    }

    if ( self twin_spirit_has_major( 2 ) )
    {
        self.ts_split = self twin_spirit_split_target( e_target );
        if ( isdefined( self.ts_split ) )
        {
            self twin_spirit_fire_at( w_weapon, self.ts_split.ts_aim_pos, self.ts_split, self.ts_shot_damage ?? n_damage );
            return;
        }
    }

    if ( isdefined( e_target ) && isagent( e_target ) && isalive( e_target ) && !( e_target.team === self.team ) )
    {
        e_target.ts_aim_pos = e_target.origin + ( 0, 0, 50 );
        if ( e_target tagexists( "j_spine4" ) ) e_target.ts_aim_pos = e_target gettagorigin( "j_spine4" );

        self twin_spirit_fire_at( w_weapon, e_target.ts_aim_pos, e_target, self.ts_shot_damage ?? n_damage );
        return;
    }
    self twin_spirit_fire_at( w_weapon, v_pos, undefined, self.ts_shot_damage ?? n_damage );
}


function twin_spirit_split_target( e_skip )
{
    self.ts_sp_best = undefined;
    self.ts_sp_dist = 4000000;
    foreach ( zombie in getaiarray() )
    {
        if ( !isdefined( zombie ) || !isalive( zombie ) || !isagent( zombie ) || zombie.team === self.team || zombie === e_skip ) continue;
        self.ts_sp_d = distancesquared( zombie.origin, self.origin );
        if ( self.ts_sp_d < self.ts_sp_dist )
        {
            self.ts_sp_dist = self.ts_sp_d;
            self.ts_sp_best = zombie;
        }
    }
    if ( !isdefined( self.ts_sp_best ) || !isdefined( self.ts_mover ) ) return undefined;
    self.ts_sp_best.ts_aim_pos = self.ts_sp_best.origin + ( 0, 0, 50 );
    if ( self.ts_sp_best tagexists( "j_spine4" ) ) self.ts_sp_best.ts_aim_pos = self.ts_sp_best gettagorigin( "j_spine4" );
    self.ts_sp_hit = physics_raycast( self.ts_mover.origin, self.ts_sp_best.ts_aim_pos, trace::create_default_contents(), undefined, 0, "physicsquery_closest", 0, 0 );
    if ( isdefined( self.ts_sp_hit[ 0 ] ) && !( self.ts_sp_hit[ 0 ][ "entity" ] === self.ts_sp_best ) ) return undefined;
    return self.ts_sp_best;
}
function twin_spirit_fire_at( w_weapon, v_pos, e_target, n_damage )
{
    self thread twin_spirit_tracer( v_pos );

    self.ts_pending = ( self.ts_pending ?? 0 ) + 1;
    self.ts_fire_time = gettime();
    if ( isdefined( e_target ) ) e_target.ts_mb_health = e_target.health;

    self thread twin_spirit_magic_bullet( w_weapon, self.ts_mover.origin + vectornormalize( v_pos - self.ts_mover.origin ) * 12, v_pos );
    waitframe();
    waitframe();
    self.ts_pending = 0;
    if ( !isdefined( e_target ) || !isalive( e_target ) || e_target.health < e_target.ts_mb_health )
    {
        if ( isdefined( e_target ) ) level.ts_mb_landed = ( level.ts_mb_landed ?? 0 ) + 1;
        twin_spirit_status( "shots " + level.ts_shots + ", real bullets landed " + ( level.ts_mb_landed ?? 0 ) + ", fallbacks " + ( level.ts_fallbacks ?? 0 ) );
        return;
    }
    if ( !isdefined( self.ts_mover ) || n_damage <= 0 )
    {
        return;
    }

    level.ts_fallbacks = ( level.ts_fallbacks ?? 0 ) + 1;
    e_target.ts_echo = 1;
    e_target.ts_wisp_hit = gettime();

    e_target dodamage( ( self twin_spirit_has_major( 1 ) ? n_damage * 0.5 : n_damage ), self.ts_mover.origin, self, self, "MOD_UNKNOWN", "<explicitweaponnone>", "torso_upper", undefined, 1073807360 );
    if ( isdefined( e_target ) ) e_target.ts_echo = undefined;

    self thread twin_spirit_feedback( e_target, ( self twin_spirit_has_major( 1 ) ? n_damage * 0.5 : n_damage ), w_weapon, v_pos );
    twin_spirit_status( "shots " + level.ts_shots + ", real bullets landed " + ( level.ts_mb_landed ?? 0 ) + ", fallbacks " + level.ts_fallbacks );
}

function twin_spirit_magic_bullet( w_weapon, v_start, v_end )
{

    if ( gettime() - ( self.ts_mb_time ?? 0 ) >= 150 ) self.ts_mb_expect = 0;
    self.ts_mb_expect = ( self.ts_mb_expect ?? 0 ) + 1;
    self.ts_mb_time = gettime();
    magicbullet( w_weapon, v_start, v_end, self, undefined, undefined, 1, 1 );
}

function twin_spirit_feedback( e_zombie, n_damage, w_weapon, v_pos )
{
    self.ts_killed = !isdefined( e_zombie ) || !isalive( e_zombie );
    mp_agent_damage::display_damage_number( self, e_zombie, "torso_upper", "MOD_RIFLE_BULLET", w_weapon, int( n_damage ), v_pos, 0, undefined, 0, 0 );
    self damagefeedback::updatedamagefeedback( "standard", self.ts_killed );
}

function twin_spirit_tracer( v_hit )
{
    if ( isdefined( level._effect[ #"w_mod_damage" ] ) ) playfx( level._effect[ #"w_mod_damage" ], v_hit );
}
function twin_spirit_status( message )
{
    setdvar( @"bo7_cp_twin_spirit_runtime", message );
}
