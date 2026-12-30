#!/usr/bin/perl
# SPDX-License-Identifier: GPL-3.0-or-later
# Fait ui/options.js et ui/reglages/<langue>.js depuis les sources du moteur (Suspect Native, GPL-3.0) :
#   perl moteur/reglages.pl <dossier du moteur> ui
# Tous les réglages de `suspect-game/src/settings.rs` y sont, sauf ceux de NON (sans effet, ou ailleurs dans Mirage).
use strict; use warnings; use JSON::PP; use utf8;
my ($src, $ui) = @ARGV; die "moteur ? ui ?\n" unless $ui;
sub slurp { open my $f, '<:encoding(UTF-8)', $_[0] or die "$_[0]: $!"; local $/; <$f> }
my $rs = slurp("$src/native/crates/suspect-game/src/settings.rs");
my %NON = map { $_ => 1 } qw(panel_scale panel_side hw_rt_host hw_rt_positions hw_rt_compact neural_rendering neural_rendering_scale
  desired_fps graphics_quality_preset texture_quality sharpen_intensity record_side monitor);
my %CAT; my @ordre;
sub cat { my ($c, @k) = @_; for (@k) { $CAT{$_} = $c; push @ordre, $_ } }
cat('picture', qw(resolution display_mode aspect_ratio stretch supersampling hdr gamma exposure color_temperature taa));
cat('scale', qw(upscaler upscaler_mode upscaler_sharpening upscaler_sharpener dlss_preset fsr4_int8 scaling_mode));
cat('rays', qw(ray_tracing ray_reconstruction rr_preset rr_raw reflection_quality global_illumination_quality lighting_quality mirror_quality light_estimate reflection_estimate fog_cap
  neutral_probe mirror_light shadow_lift water_light distant_rt_shadows rt_directional_shadows rt_local_shadows rt_lod_light_shadows rt_dynamic_shadows bvh_quality ssro_sample_count alpha_transmission subsurface_scatter_quality timecycle_quality));
cat('shadows', qw(directional_shadow_quality local_shadow_quality shadow_soft_shadows shadow_long_shadows directional_screen_space_shadow_quality world_height_shadow_quality shadow_grass_shadows
  shadow_particle_shadows shadow_alpha_shadow_quality shadow_alpha_tinted_shadows));
cat('effects', qw(motion_blur motion_blur_scale motion_blur_limit depth_of_field vignette aim_vignette dark_edges screen_overlay darkening_strength lens_flare lens_flares_screen_res_div_exponent heat_haze
  particle_quality volumetrics_quality volumetrics_lighting_quality volumetrics_raymarch_resolution_unclamped));
cat('textures', qw(texture_detail sharper_textures aniso mip_bias texture_level_bias texture_streaming_quality texture_upgrades_a_frame people_texture_limit people_props_texture_limit vehicle_texture_limit
  weapon_texture_limit decal_quality decoration_texture_shift pom_quality texture_distance_all texture_distance_high_mat texture_distance_medium_mat texture_distance_low_mat texture_distance_buildings
  texture_distance_objects texture_distance_hd_models texture_distance_lone_hd texture_distance_distant texture_distance_far_1 texture_distance_far_2 texture_distance_far_3 texture_distance_far_4));
cat('world', qw(crowd_density traffic_density draw_distance weather object_detail_distance small_cull_threshold imposter_quality grass_lod tree_quality tree_tessellation_enabled tessellation deepsurface_quality
  vehicle_hd_count vehicle_lod_bias damage_models_enabled hair_simulation_quality hair_gpu_memory_budget fur_display_quality));
cat('water', qw(water_quality water_lighting_quality water_reflection_ssr water_reflection_res_x water_reflection_res_y water_filter water_simulation_quality water_surface_wave_sim_quality water_tessellation_quality));
cat('frames', qw(frame_rate frame_generation frame_generator stay_under_screen reflex frame_warp frame_warp_reach sync_interval tearing pace background_fps pause_idle vrs_enabled async_compute_enabled transfer_queues_enabled));
cat('memory', qw(card_budget rrb stream_budget ram_trim pipeline_release audio_heap_lock nvapi_cvv));
cat('game', qw(language hud_placement hud_scale first_person first_person_fov cutscene_bars pause_bars map_msaa skip_intro skip_start keep_awake dark_title dsp_gain screenshot_folder menu_key));
cat('engine', qw(leave_out fog_filter preload_workers adapter));
# Ce que vaut « par défaut » quand c'est certain : la carte montre alors cette valeur au lieu de « Par défaut ».
my %DEF = (ray_tracing => 'hardware', ray_reconstruction => 'off', rr_raw => 'off', hdr => 'off', fsr4_int8 => 'off', first_person => 'off', distant_rt_shadows => 'on', water_light => 'on', light_estimate => '0.8',
  fog_cap => '1', mirror_light => '1', neutral_probe => 'off', heat_haze => 'on', shadow_lift => 'off', weather => 'game', leave_out => 'run',
  upscaler_mode => 'quality', upscaler_sharpening => '0.2', upscaler_sharpener => 'rcas', reflex => 'on', frame_warp => 'off', frame_warp_reach => '1.9°', nvapi_cvv => 'off', frame_generation => 'off',
  stay_under_screen => 'off', sharper_textures => 'off', darkening_strength => 'custom', mip_bias => 'off', display_mode => 'borderless', hud_placement => 'centered', hud_scale => '100%', exposure => '0.0', color_temperature => '0%',
  reflection_estimate => 'off', depth_of_field => 'on', vignette => 'on', aim_vignette => 'on', dark_edges => 'on', screen_overlay => 'on', lens_flare => 'on', aspect_ratio => '16:9', supersampling => 'off', stretch => 'off',
  pace => 'off', pause_idle => 'off', pause_bars => 'on', cutscene_bars => 'on', skip_intro => 'off', skip_start => 'off', keep_awake => 'on', dark_title => 'auto', dsp_gain => '100%', screenshot_folder => 'suspect', preload_workers => 'auto',
  crowd_density => '100%', traffic_density => '100%', draw_distance => '100%', texture_detail => 'full');
my %LISTE; while ($rs =~ /const ([A-Z_]+): &\[Choice\] = &\[(.*?)\];/gs) { $LISTE{$1} = $2 }
sub choix {
  my $c = shift; $c = $LISTE{$1} if $c =~ /^\s*([A-Z_]+)\s*,?\s*$/ && $LISTE{$1};
  return [ $1 =~ /(\d+)/g ] if $c =~ /degrees!\[(.*?)\]/s;
  [ $c =~ /c\("([^"]*)"/g ];
}
my %O;
while ($rs =~ /\n    (?:Setting \{|ours\(|untested\()(.*?)\n    ?(?=\S)(?:\}|\)|)/gs) { }
for my $b (split /\n    (?=Setting \{|untested\(|ours\()/, ($rs =~ /pub const SETTINGS: &\[Setting\] = &\[(.*?)\n\];/s)[0]) {
  my ($k, $label, $about, $c, $w, $av);
  if ($b =~ /^\s*(?:untested|ours)\(\s*"([^"]+)",\s*"([^"]+)",\s*"((?:[^"\\]|\\.)*)",\s*(.*)\)/s) {
    ($k, $label, $about) = ($1, $2, $3); my $r = $4; $av = $b =~ /untested\(/;
    $w = $r =~ /When::(\w+)/ ? $1 : 'Now'; $r =~ s/,\s*When::.*//s;
    if ($r =~ /(&\[.*\])\s*$/s) { $c = $1 } elsif ($r =~ /,\s*([A-Z_]+)\s*$/) { $c = $1 }
  } elsif ($b =~ /key: "([^"]+)"/) {
    $k = $1; ($label) = $b =~ /label: "([^"]+)"/; ($about) = $b =~ /about: "((?:[^"\\]|\\.)*)"/s; ($c) = $b =~ /\bchoices: (.*?),\s*when:/s; ($w) = $b =~ /when: When::(\w+)/; $av = 0;
  } else { next }
  $about //= ''; $about =~ s/\\\n\s*//g; $about =~ s/\\"/"/g;
  $O{$k} = { key => $k, en => $label, about => $about, choices => choix($c // ''), when => $w // 'Now', av => $av ? 1 : 0 };
}
$O{language} = { key => 'language', en => 'Language', about => '', choices => [qw(en de fr pl tr zh-CN zh-TW es pt-BR ru it cs)], when => 'Now', av => 0 };
# Ceux que le launcher donne au moteur par une variable au lancement (TUNE dans main.rs).
my %VAR = (aniso => [qw(16 8 4 2 0)], tearing => [qw(1 0)], card_budget => [qw(4096 6144 8192 10240 12288 16384 20480)], rrb => [qw(0 1)], stream_budget => [qw(2000 2200 2500 3000 4000 5000 6000)],
  ram_trim => [qw(driver-cache soft whole off)], pipeline_release => [qw(1 0)], audio_heap_lock => [qw(0 1)], water_filter => [qw(0 1)], fog_filter => [qw(0 1)], adapter => ['#1', '#2', '#3', '#4']);
my %VDEF = (aniso => '16', tearing => '1', rrb => '0', ram_trim => 'driver-cache', pipeline_release => '1', audio_heap_lock => '0', water_filter => '0', fog_filter => '0');
$O{$_} = { key => $_, choices => $VAR{$_}, when => 'Start', av => 0, tune => 1, about => '' } for keys %VAR;
$O{ray_tracing}{choices} = [qw(hardware off)] if $O{ray_tracing};    # « software » est la même chose dans ce moteur
my %AUTRE = (upscaler_sharpener => 'sharpener', dark_edges => 'screen_gradient');
my (@out, @vus);
for my $k (@ordre) {
  my $o = $O{$k} or do { warn "pas dans le moteur : $k\n"; next }; @{ $o->{choices} } or warn "sans choix : $k\n";
  my %x = (key => $k, group => $CAT{$k}, when => $o->{when}, choices => $o->{choices}); $x{av} = 1 if $o->{av}; $x{tune} = 1 if $o->{tune};
  my $d = $o->{tune} ? $VDEF{$k} : $DEF{$k}; if (defined $d) { grep { $_ eq $d } @{ $o->{choices} } or die "défaut $k=$d"; $x{def} = $d }
  push @out, \%x; push @vus, $k;
}
for (sort keys %O) { warn "oublié : $_\n" unless $CAT{$_} || $NON{$_} }
my $js = JSON::PP->new->canonical; 
open my $f, '>:encoding(UTF-8)', "$ui/options.js" or die; print $f "// SPDX-License-Identifier: GPL-3.0-or-later\n// Fait par moteur/reglages.pl depuis le moteur (Suspect Native 3.1.1, GPL-3.0). Clé, choix, valeur d'office quand elle est\n// connue (def), quand le changement compte (Now, Reset, Start), av : réglage avancé, tune : donné par une variable au lancement.\nconst REGLAGES = {};\nconst OPTIONS = [\n" . join(",\n", map { $js->encode($_) } @out) . "\n];\n"; close $f;
mkdir "$ui/reglages";
my $en = decode_json(do { open my $e, '<', "$src/locales/en.json"; local $/; <$e> })->{messages};
my %MOT = ('off' => 'menu.choice.off', 'on' => 'menu.choice.on', map({ $_ => "menu.choice.$_" } qw(low medium high ultra quality balanced performance unlimited boost full native)),
  '1 level down' => 'menu.choice.1_level_down', '2 levels down' => 'menu.choice.2_levels_down', 'ultra quality' => 'menu.choice.ultra_quality', 'ultra performance' => 'menu.choice.ultra_performance',
  'borderless' => 'look.display.borderless', 'windowed' => 'look.display.windowed', 'driver-cache' => 'look.ram_trim.driver_cache', 'soft' => 'look.ram_trim.soft', 'whole' => 'look.ram_trim.whole',
  'custom' => 'look.start.darkening_strength.custom', 'game' => 'look.start.weather.game', 'rain' => 'look.start.weather.rain', 'varied' => 'look.start.weather.varied', 'run' => 'look.start.leave_out.run',
  'left out' => 'look.start.leave_out.left_out', 'auto' => 'look.start.mip_bias.auto', 'auto-soft' => 'look.start.mip_bias.auto_soft', 'no cap' => 'look.start.fog_cap.none');
for my $l (qw(fr en de es it pl pt-BR ru tr cs zh-CN zh-TW)) {
  my $m = decode_json(do { open my $e, '<', "$src/locales/$l.json" or die; local $/; <$e> })->{messages};
  my (%n, %w);
  for my $k (@vus) {
    my $a = $AUTRE{$k} // $k; my @p = ("setting.$k", "look.start.$a");
    my ($nom) = grep { defined } map { $m->{"$_.label"} } @p; ($nom) = grep { defined } map { $en->{"$_.label"} } @p unless defined $nom; $nom //= $O{$k}{en} // $k;
    my ($dit) = grep { defined } map { $m->{"$_.about"} } @p; $dit //= $O{$k}{about};
    $nom = ucfirst lc $nom if $nom =~ /^[A-ZÉÈ ]{5,}$/ && $nom ne 'HDR';
    $nom = "Ray tracing" if $k eq "ray_tracing" && $l eq "fr"; # le mot que tout le monde emploie
    $n{$k} = [ $nom, $dit ];
  }
  for (keys %MOT) { my $t = $m->{ $MOT{$_} } // $en->{ $MOT{$_} } or die "mot $_"; $w{$_} = ucfirst $t }
  open my $g, '>:encoding(UTF-8)', "$ui/reglages/$l.js" or die;
  print $g "// SPDX-License-Identifier: GPL-3.0-or-later\n// Fait par moteur/reglages.pl : les noms et les aides viennent des traductions de Suspect Native (GPL-3.0).\nREGLAGES['$l'] = " . $js->encode({ n => \%n, w => \%w }) . ";\n";
}
printf "%d réglages\n", scalar @out;
