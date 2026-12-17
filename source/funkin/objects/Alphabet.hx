package funkin.objects;

import flixel.group.FlxSpriteGroup;

class Alphabet extends FlxSpriteGroup{
    var letterScaleValue:Float = 1;
    var desiredHeight:Float = 30;
    public function new(x:Float, y:Float, text:String = "test", desiredHeight:Float = 30, bold:Bool = true){
        super(x, y);
        this.desiredHeight = desiredHeight;
        for(i in 0...text.length){
            var letter:FlxSprite = new FlxSprite();
            var char:String = text.charAt(i);
            if(char == ' '){
                char = 'o';
                letter.visible = false;
            }
            letter.frames = Paths.sparrow("alphabet", 'images/shared', ENGINE, letter, true, true);
            letter.animation.addByPrefix(char, get_anim_name(char, bold), 24, true);
            letter.animation.play(char);
            if(i == 0) letterScaleValue = desiredHeight/letter.height;
            letter.scale.set(letterScaleValue, letterScaleValue);
            letter.updateHitbox();
            letter.x = this.x;
            if(i != 0) letter.x = this.members[i-1].x + this.members[i-1].width;
            letter.y = this.y;
            this.add(letter);
        }
    }

    public function changeText(newText:String, bold:Bool = true):Void{
        this.forEach(function(letter:FlxSprite){
            letter.destroy();
        });

        this.clear();

        if(newText.length > 0){
            for(i in 0...newText.length){
                var letter:FlxSprite = new FlxSprite();
                var char:String = newText.charAt(i);
                if(char == ' '){
                    char = 'o';
                    letter.visible = false;
                }
                letter.frames = Paths.sparrow("alphabet", 'images/shared', ENGINE, letter, true, true);
                letter.animation.addByPrefix(char, get_anim_name(char, bold), 24, true);
                letter.animation.play(char);
                if(i == 0) letterScaleValue = desiredHeight/letter.height;
                letter.scale.set(letterScaleValue, letterScaleValue);
                letter.updateHitbox();
                letter.x = this.x;
                if(i != 0) letter.x = this.members[i-1].x + this.members[i-1].width;
                letter.y = this.y;
                this.add(letter);
            }
        }
    }

    function get_anim_name(char:String, bold:Bool = true) {
        var numbers:Array<String> = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
        if (bold) {
            if (numbers.contains(char)) {
                return 'bold' + char;
            } else if (char.toLowerCase() == char.toUpperCase()) {
                return char;
            } else {
                return char.toUpperCase() + " bold";
            }
        } else {
            if (char.toLowerCase() == char.toUpperCase()) {
                return char;
            } else {
                if (char.toLowerCase() == char) {
                    return char + " lowercase";
                } else if (char.toUpperCase() == char) {
                    return char + " capital";
                }
            }
        }

        return char + " bold";
    }
}